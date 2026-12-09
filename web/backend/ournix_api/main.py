from __future__ import annotations

import hashlib
import os
import re
import secrets
import string
import uuid
from contextlib import asynccontextmanager
from pathlib import Path
from typing import Any

from fastapi import Depends, FastAPI, File, HTTPException, Query, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, PlainTextResponse
from sqlalchemy import desc, select, text
from sqlalchemy.orm import Session

from ournix_api.catalog import (
    load_catalog,
    render_blueprint_flake,
    theme_swatches,
    validate_blueprint_spec,
    validate_tier1_art,
    validate_tier1_theme,
)
from ournix_api.db import get_db, init_db
from ournix_api.models import ArtPack, Blueprint, HardwareSubmission, ThemePack
from ournix_api.schemas import (
    BlueprintCreate,
    BlueprintForkRequest,
    BlueprintResponse,
    BlueprintSpec,
    HardwareSubmissionCreate,
    HardwareSubmissionResponse,
    Tier1ArtCreate,
    Tier1ArtResponse,
    Tier1ThemeCreate,
    Tier1ThemeResponse,
    ValidationResponse,
)

SHORT_ALPHABET = string.ascii_lowercase + string.digits


def _generate_short_code(db: Session, length: int = 6) -> str:
    for _ in range(16):
        code = "".join(secrets.choice(SHORT_ALPHABET) for _ in range(length))
        exists = db.execute(
            select(Blueprint.id).where(Blueprint.short_code == code)
        ).scalar_one_or_none()
        if exists is None:
            return code
    raise RuntimeError("Could not allocate unique short code")


def _theme_to_response(theme: ThemePack) -> Tier1ThemeResponse:
    return Tier1ThemeResponse(
        id=theme.id,
        name=theme.name,
        description=theme.description,
        author=theme.author,
        polarity=theme.polarity,
        spec=theme.spec,
        previewPalette=theme.preview_palette,
        likesCount=theme.likes_count,
        createdAt=theme.created_at,
    )


def _art_to_response(art: ArtPack) -> Tier1ArtResponse:
    return Tier1ArtResponse(
        id=art.id,
        name=art.name,
        description=art.description,
        author=art.author,
        desktop=art.desktop,
        wm=art.wm,
        shell=art.shell,
        themeId=art.theme_id,
        tier1ThemeId=art.tier1_theme_id,
        spec=art.spec,
        previewPalette=art.preview_palette,
        screenshots=list(art.spec.get("screenshots", [])),
        likesCount=art.likes_count,
        createdAt=art.created_at,
    )


def _resolve_blueprint_tiers(
    spec_obj: BlueprintSpec, db: Session
) -> tuple[dict[str, Any] | None, dict[str, Any] | None]:
    tier1_art_spec: dict[str, Any] | None = None
    tier1_theme_spec: dict[str, Any] | None = None

    if spec_obj.tier1_art_id:
        art_row = db.get(ArtPack, spec_obj.tier1_art_id)
        if art_row is not None:
            tier1_art_spec = art_row.spec
            if not spec_obj.tier1_theme_id and art_row.tier1_theme_id:
                th_row = db.get(ThemePack, art_row.tier1_theme_id)
                if th_row is not None:
                    tier1_theme_spec = th_row.spec

    if spec_obj.tier1_theme_id:
        th_row = db.get(ThemePack, spec_obj.tier1_theme_id)
        if th_row is not None:
            tier1_theme_spec = th_row.spec

    return tier1_art_spec, tier1_theme_spec


def _blueprint_to_response(bp: Blueprint, db: Session) -> BlueprintResponse:
    catalog = load_catalog()
    spec_obj = BlueprintSpec.model_validate(bp.spec)
    tier1_spec, tier1_theme_spec = _resolve_blueprint_tiers(spec_obj, db)

    validation = validate_blueprint_spec(
        spec_obj,
        catalog,
        tier1_art_exists=(tier1_spec is not None),
        tier1_theme_exists=(tier1_theme_spec is not None),
        community_art_spec=tier1_spec,
    )
    flake_nix = render_blueprint_flake(
        spec_obj,
        tier1_art=tier1_spec,
        tier1_theme=tier1_theme_spec,
        catalog=catalog,
    )
    return BlueprintResponse(
        id=bp.id,
        shortCode=bp.short_code,
        name=bp.name,
        description=bp.description,
        author=bp.author,
        tags=bp.tags,
        isPublic=bp.is_public,
        forksCount=bp.forks_count,
        downloadsCount=bp.downloads_count,
        spec=bp.spec,
        tier1Art=tier1_spec,
        tier1Theme=tier1_theme_spec,
        validation=validation,
        flakeNix=flake_nix,
        createdAt=bp.created_at,
        updatedAt=bp.updated_at,
    )


@asynccontextmanager
async def lifespan(_app: FastAPI):
    init_db()
    load_catalog()
    yield


app = FastAPI(title="Ournix API", version="0.2.0", lifespan=lifespan)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/api/health")
def health(db: Session = Depends(get_db)):
    db.execute(text("SELECT 1"))
    cat = load_catalog()
    return {
        "status": "ok",
        "catalogVersion": cat.get("version", 2),
        "quirksCount": len(cat.get("quirks", [])),
    }


@app.get("/api/catalog")
def get_catalog(db: Session = Depends(get_db)):
    cat = dict(load_catalog())

    theme_rows = db.execute(
        select(ThemePack).order_by(desc(ThemePack.likes_count), desc(ThemePack.created_at))
    ).scalars().all()
    community_themes = [
        {
            "id": row.id,
            "name": row.name,
            "description": row.description,
            "author": row.author,
            "license": "AGPL-3.0-or-later",
            "tags": ["community", "tier1", row.polarity],
            "platforms": ["x86_64-linux", "aarch64-linux"],
            "requires": [],
            "conflicts": [],
            "cachePolicy": "nixos-cache",
            "kind": "theme",
            "tier": 1,
            "polarity": row.polarity,
            "palette": row.spec.get("palette", {}),
            "swatches": row.preview_palette,
            "fonts": {
                "ui": row.spec.get("fontUi", "Noto Sans"),
                "mono": row.spec.get("fontMono", "JetBrainsMono Nerd Font"),
            },
            "icons": row.spec.get("iconTheme", "breeze-dark"),
            "cursor": row.spec.get("cursorTheme", "breeze_cursors"),
            "rounding": row.spec.get("rounding", 6),
            "likesCount": row.likes_count,
            "spec": row.spec,
        }
        for row in theme_rows
    ]
    cat["communityThemes"] = community_themes

    community_rows = db.execute(
        select(ArtPack).order_by(desc(ArtPack.likes_count), desc(ArtPack.created_at))
    ).scalars().all()
    community_art = [
        {
            "id": row.id,
            "name": row.name,
            "description": row.description,
            "author": row.author,
            "license": "AGPL-3.0-or-later",
            "tags": ["community", "tier1", row.wm or row.desktop],
            "platforms": ["x86_64-linux", "aarch64-linux"],
            "requires": [],
            "conflicts": [],
            "cachePolicy": "nixos-cache",
            "desktop": row.desktop,
            "wm": row.wm,
            "shell": row.shell,
            "theme": row.theme_id,
            "tier1ThemeId": row.tier1_theme_id,
            "kind": "art",
            "tier": 1,
            "likesCount": row.likes_count,
            "preview": {
                "summary": row.description or row.name,
                "palette": row.preview_palette,
                "fonts": [
                    row.spec.get("fontUi", "Noto Sans"),
                    row.spec.get("fontMono", "JetBrainsMono Nerd Font"),
                ],
                "apps": row.spec.get("apps", []),
                "screenshots": row.spec.get("screenshots", []),
            },
            "spec": row.spec,
        }
        for row in community_rows
    ]
    cat["communityArt"] = community_art
    return cat


@app.post("/api/validate", response_model=ValidationResponse)
def validate_spec(spec: BlueprintSpec, db: Session = Depends(get_db)):
    cat = load_catalog()
    tier1_art_spec, tier1_theme_spec = _resolve_blueprint_tiers(spec, db)
    return validate_blueprint_spec(
        spec,
        cat,
        tier1_art_exists=(tier1_art_spec is not None),
        tier1_theme_exists=(tier1_theme_spec is not None),
        community_art_spec=tier1_art_spec,
    )


@app.get("/api/blueprints", response_model=list[BlueprintResponse])
def list_blueprints(
    q: str | None = Query(default=None),
    limit: int = Query(default=50, ge=1, le=200),
    db: Session = Depends(get_db),
):
    stmt = (
        select(Blueprint)
        .where(Blueprint.is_public.is_(True))
        .order_by(desc(Blueprint.created_at))
        .limit(limit)
    )
    rows = db.execute(stmt).scalars().all()
    if q:
        ql = q.lower()
        rows = [
            r
            for r in rows
            if ql in r.name.lower()
            or ql in r.description.lower()
            or ql in r.short_code.lower()
            or any(ql in t.lower() for t in r.tags)
        ]
    return [_blueprint_to_response(r, db) for r in rows]


@app.post("/api/blueprints", response_model=BlueprintResponse, status_code=201)
def create_blueprint(payload: BlueprintCreate, db: Session = Depends(get_db)):
    cat = load_catalog()
    tier1_art_spec, tier1_theme_spec = _resolve_blueprint_tiers(payload.spec, db)

    validation = validate_blueprint_spec(
        payload.spec,
        cat,
        tier1_art_exists=(tier1_art_spec is not None),
        tier1_theme_exists=(tier1_theme_spec is not None),
        community_art_spec=tier1_art_spec,
    )
    if not validation.valid:
        raise HTTPException(status_code=422, detail=validation.errors)

    bp = Blueprint(
        short_code=_generate_short_code(db),
        name=payload.name,
        description=payload.description,
        author=payload.author,
        tags=payload.tags,
        is_public=payload.is_public,
        spec=payload.spec.model_dump(by_alias=True),
    )
    db.add(bp)
    db.commit()
    db.refresh(bp)
    return _blueprint_to_response(bp, db)


@app.get("/api/blueprints/{code}", response_model=BlueprintResponse)
def get_blueprint(code: str, db: Session = Depends(get_db)):
    bp = db.execute(
        select(Blueprint).where(Blueprint.short_code == code)
    ).scalar_one_or_none()
    if bp is None:
        raise HTTPException(status_code=404, detail=f"Blueprint '{code}' not found")
    bp.downloads_count += 1
    db.commit()
    db.refresh(bp)
    return _blueprint_to_response(bp, db)


@app.get("/api/blueprints/{code}/flake.nix", response_class=PlainTextResponse)
def get_blueprint_flake(code: str, db: Session = Depends(get_db)):
    bp = db.execute(
        select(Blueprint).where(Blueprint.short_code == code)
    ).scalar_one_or_none()
    if bp is None:
        raise HTTPException(status_code=404, detail=f"Blueprint '{code}' not found")
    spec_obj = BlueprintSpec.model_validate(bp.spec)
    tier1_spec, tier1_theme_spec = _resolve_blueprint_tiers(spec_obj, db)
    return render_blueprint_flake(
        spec_obj,
        tier1_art=tier1_spec,
        tier1_theme=tier1_theme_spec,
        catalog=load_catalog(),
    )


@app.post("/api/blueprints/{code}/fork", response_model=BlueprintResponse, status_code=201)
def fork_blueprint(
    code: str,
    req: BlueprintForkRequest | None = None,
    db: Session = Depends(get_db),
):
    src = db.execute(
        select(Blueprint).where(Blueprint.short_code == code)
    ).scalar_one_or_none()
    if src is None:
        raise HTTPException(status_code=404, detail=f"Blueprint '{code}' not found")

    src.forks_count += 1
    forked = Blueprint(
        short_code=_generate_short_code(db),
        name=(req.name if req and req.name else f"{src.name} (Fork)"),
        description=src.description,
        author=(req.author if req else "community"),
        tags=list(src.tags),
        is_public=True,
        spec=dict(src.spec),
    )
    db.add(forked)
    db.commit()
    db.refresh(forked)
    return _blueprint_to_response(forked, db)


@app.get("/api/themes", response_model=list[Tier1ThemeResponse])
def list_themes(db: Session = Depends(get_db)):
    rows = db.execute(
        select(ThemePack).order_by(desc(ThemePack.likes_count), desc(ThemePack.created_at))
    ).scalars().all()
    return [_theme_to_response(r) for r in rows]


@app.post("/api/themes", response_model=Tier1ThemeResponse, status_code=201)
def create_theme(payload: Tier1ThemeCreate, db: Session = Depends(get_db)):
    cat = load_catalog()
    errors = validate_tier1_theme(payload, cat)
    if errors:
        raise HTTPException(status_code=422, detail=errors)

    existing_official = {u["id"] for u in cat.get("themes", [])}
    if payload.id in existing_official or db.get(ThemePack, payload.id) is not None:
        raise HTTPException(status_code=409, detail=f"Theme '{payload.id}' already exists")

    spec_dict = payload.model_dump(by_alias=True)
    row = ThemePack(
        id=payload.id,
        name=payload.name,
        description=payload.description,
        author=payload.author,
        polarity=payload.polarity,
        spec=spec_dict,
        preview_palette=theme_swatches(payload.palette),
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    return _theme_to_response(row)


@app.get("/api/themes/{theme_id}", response_model=Tier1ThemeResponse)
def get_theme(theme_id: str, db: Session = Depends(get_db)):
    row = db.get(ThemePack, theme_id)
    if row is None:
        raise HTTPException(status_code=404, detail=f"Theme '{theme_id}' not found")
    return _theme_to_response(row)


@app.post("/api/themes/{theme_id}/like", response_model=Tier1ThemeResponse)
def like_theme(theme_id: str, db: Session = Depends(get_db)):
    row = db.get(ThemePack, theme_id)
    if row is None:
        raise HTTPException(status_code=404, detail=f"Theme '{theme_id}' not found")
    row.likes_count += 1
    db.commit()
    db.refresh(row)
    return _theme_to_response(row)


@app.get("/api/art", response_model=list[Tier1ArtResponse])
def list_art(db: Session = Depends(get_db)):
    rows = db.execute(
        select(ArtPack).order_by(desc(ArtPack.likes_count), desc(ArtPack.created_at))
    ).scalars().all()
    return [_art_to_response(r) for r in rows]


@app.post("/api/art", response_model=Tier1ArtResponse, status_code=201)
def create_art(payload: Tier1ArtCreate, db: Session = Depends(get_db)):
    cat = load_catalog()
    t1_theme_row = db.get(ThemePack, payload.tier1_theme_id) if payload.tier1_theme_id else None
    errors = validate_tier1_art(
        payload, cat, tier1_theme_exists=(t1_theme_row is not None)
    )
    if errors:
        raise HTTPException(status_code=422, detail=errors)

    existing_official = {u["id"] for u in cat.get("art", [])}
    if payload.id in existing_official or db.get(ArtPack, payload.id) is not None:
        raise HTTPException(status_code=409, detail=f"Art pack '{payload.id}' already exists")

    preview_palette = payload.palette
    if payload.wm:
        if t1_theme_row is not None:
            preview_palette = t1_theme_row.preview_palette
        elif payload.theme_id:
            official_theme = next(
                (t for t in cat.get("themes", []) if t["id"] == payload.theme_id),
                None,
            )
            if official_theme:
                preview_palette = official_theme.get("swatches", payload.palette)

    spec_dict = payload.model_dump(by_alias=True)
    art = ArtPack(
        id=payload.id,
        name=payload.name,
        description=payload.description,
        author=payload.author,
        desktop=payload.wm or payload.desktop,
        wm=payload.wm,
        shell=payload.shell if payload.wm else None,
        theme_id=payload.theme_id,
        tier1_theme_id=payload.tier1_theme_id,
        spec=spec_dict,
        preview_palette=preview_palette,
    )
    db.add(art)
    db.commit()
    db.refresh(art)
    return _art_to_response(art)


@app.get("/api/art/{art_id}", response_model=Tier1ArtResponse)
def get_art(art_id: str, db: Session = Depends(get_db)):
    art = db.get(ArtPack, art_id)
    if art is None:
        raise HTTPException(status_code=404, detail=f"Art pack '{art_id}' not found")
    return _art_to_response(art)


@app.post("/api/art/{art_id}/like", response_model=Tier1ArtResponse)
def like_art(art_id: str, db: Session = Depends(get_db)):
    art = db.get(ArtPack, art_id)
    if art is None:
        raise HTTPException(status_code=404, detail=f"Art pack '{art_id}' not found")
    art.likes_count += 1
    db.commit()
    db.refresh(art)
    return _art_to_response(art)


@app.post(
    "/api/hardware-submissions",
    response_model=HardwareSubmissionResponse,
    status_code=201,
)
def submit_hardware(payload: HardwareSubmissionCreate, db: Session = Depends(get_db)):
    row = HardwareSubmission(
        sys_vendor=payload.sys_vendor,
        product_name=payload.product_name,
        pci_ids=payload.pci_ids,
        matched_machine=payload.matched_machine,
        matched_quirks=payload.matched_quirks,
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    return HardwareSubmissionResponse(
        id=row.id,
        sysVendor=row.sys_vendor,
        productName=row.product_name,
        pciIds=row.pci_ids,
        matchedMachine=row.matched_machine,
        matchedQuirks=row.matched_quirks,
        createdAt=row.created_at,
    )


@app.get("/api/hardware-submissions", response_model=list[HardwareSubmissionResponse])
def list_hardware_submissions(
    limit: int = Query(default=50, ge=1, le=200),
    db: Session = Depends(get_db),
):
    rows = db.execute(
        select(HardwareSubmission)
        .order_by(desc(HardwareSubmission.created_at))
        .limit(limit)
    ).scalars().all()
    return [
        HardwareSubmissionResponse(
            id=r.id,
            sysVendor=r.sys_vendor,
            productName=r.product_name,
            pciIds=r.pci_ids,
            matchedMachine=r.matched_machine,
            matchedQuirks=r.matched_quirks,
            createdAt=r.created_at,
        )
        for r in rows
    ]


def _iso_dir() -> Path:
    return Path(os.environ.get("OURNIX_ISO_DIR", "/tmp/ournix-isos"))


def _upload_dir() -> Path:
    return Path(os.environ.get("OURNIX_UPLOAD_DIR", "/tmp/ournix-uploads"))


MAX_SCREENSHOT_BYTES = 5 * 1024 * 1024
ALLOWED_UPLOAD_FILENAME = re.compile(r"^[a-f0-9-]+\.(png|jpg|jpeg|webp)$")


def _detect_image_ext(data: bytes, content_type: str | None) -> str | None:
    if data.startswith(b"\x89PNG\r\n\x1a\n") and content_type in (None, "", "image/png"):
        return "png"
    if data.startswith(b"\xff\xd8\xff") and content_type in (None, "", "image/jpeg", "image/jpg"):
        return "jpg"
    if (
        len(data) >= 12
        and data[:4] == b"RIFF"
        and data[8:12] == b"WEBP"
        and content_type in (None, "", "image/webp")
    ):
        return "webp"
    return None


@app.post("/api/uploads/screenshot", status_code=201)
async def upload_screenshot(file: UploadFile = File(...)):
    data = await file.read(MAX_SCREENSHOT_BYTES + 1)
    if len(data) > MAX_SCREENSHOT_BYTES:
        raise HTTPException(status_code=413, detail="Screenshot exceeds 5 MiB limit")
    ext = _detect_image_ext(data, file.content_type)
    if ext is None:
        raise HTTPException(
            status_code=422,
            detail="Unsupported image format; upload a valid PNG, JPEG, or WebP file",
        )
    upload_dir = _upload_dir()
    upload_dir.mkdir(parents=True, exist_ok=True)
    filename = f"{uuid.uuid4().hex}.{ext}"
    (upload_dir / filename).write_bytes(data)
    return {
        "url": f"/api/uploads/{filename}",
        "filename": filename,
        "sizeBytes": len(data),
    }


@app.get("/api/uploads/{filename}")
def get_uploaded_screenshot(filename: str):
    if not ALLOWED_UPLOAD_FILENAME.match(filename):
        raise HTTPException(status_code=400, detail="Invalid screenshot filename")
    target = _upload_dir() / filename
    if not target.is_file():
        raise HTTPException(status_code=404, detail="Screenshot not found")
    media_types = {
        ".png": "image/png",
        ".jpg": "image/jpeg",
        ".jpeg": "image/jpeg",
        ".webp": "image/webp",
    }
    return FileResponse(target, media_type=media_types.get(target.suffix.lower()))


@app.get("/api/isos")
def list_isos():
    iso_dir = _iso_dir()
    if not iso_dir.is_dir():
        return []
    out = []
    for p in sorted(iso_dir.glob("*.iso")):
        if not p.is_file():
            continue
        h = hashlib.sha256()
        with p.open("rb") as f:
            for chunk in iter(lambda: f.read(1024 * 1024), b""):
                h.update(chunk)
        fname_l = p.name.lower()
        if "apple" in fname_l:
            arch = "aarch64"
            platform_family = "apple-silicon"
        elif "aarch64" in fname_l or "arm64" in fname_l:
            arch = "aarch64"
            platform_family = "aarch64"
        else:
            arch = "x86_64"
            platform_family = "amd64"
        out.append(
            {
                "filename": p.name,
                "arch": arch,
                "platformFamily": platform_family,
                "sizeBytes": p.stat().st_size,
                "sha256": h.hexdigest(),
                "downloadUrl": f"/api/isos/{p.name}",
            }
        )
    return out


@app.get("/api/isos/{filename}")
def download_iso(filename: str):
    if "/" in filename or ".." in filename or not filename.endswith(".iso"):
        raise HTTPException(status_code=400, detail="Invalid ISO filename")
    target = _iso_dir() / filename
    if not target.is_file():
        raise HTTPException(status_code=404, detail="ISO not found")
    return FileResponse(target, media_type="application/octet-stream", filename=filename)


@app.get("/api/cache-info")
def cache_info():
    return {
        "cacheUrl": os.environ.get("OURNIX_CACHE_URL", "http://127.0.0.1:8085"),
        "publicKey": os.environ.get("OURNIX_CACHE_PUBKEY", ""),
    }
