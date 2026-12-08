from __future__ import annotations

import json
import os
from functools import lru_cache
from pathlib import Path
from typing import Any

from ournix_api.schemas import BlueprintSpec, Tier1ArtCreate, ValidationResponse

CACHE_SEVERITY = {
    "nixos-cache": 0,
    "homelab-cache": 1,
    "local-build": 2,
}


def find_catalog_path() -> Path:
    env_path = os.environ.get("OURNIX_CATALOG_PATH")
    if env_path:
        return Path(env_path)
    repo_root = Path(__file__).resolve().parents[3]
    candidates = [
        repo_root / "wizard" / "testdata" / "catalog.json",
        Path("/etc/ournix/catalog.json"),
    ]
    for c in candidates:
        if c.is_file():
            return c
    raise FileNotFoundError("Could not locate catalog.json; set OURNIX_CATALOG_PATH")


@lru_cache(maxsize=1)
def load_catalog() -> dict[str, Any]:
    path = find_catalog_path()
    return json.loads(path.read_text(encoding="utf-8"))


def validate_tier1_art(spec: Tier1ArtCreate, catalog: dict[str, Any]) -> list[str]:
    allow = catalog.get("tier1Allowlist", {})
    errors: list[str] = []

    if spec.desktop not in allow.get("desktops", []):
        errors.append(f"Unsupported desktop '{spec.desktop}'")
    if spec.color_scheme not in allow.get("colorSchemes", []):
        errors.append(f"Unsupported colorScheme '{spec.color_scheme}'")
    if spec.theme not in allow.get("themes", []):
        errors.append(f"Unsupported theme '{spec.theme}'")
    if spec.icon_theme not in allow.get("iconThemes", []):
        errors.append(f"Unsupported iconTheme '{spec.icon_theme}'")
    if spec.font_mono not in allow.get("fonts", []):
        errors.append(f"Unsupported fontMono '{spec.font_mono}'")
    if spec.font_ui not in allow.get("fonts", []):
        errors.append(f"Unsupported fontUi '{spec.font_ui}'")
    if spec.konsole_color_scheme not in allow.get("konsoleColorSchemes", []):
        errors.append(f"Unsupported konsoleColorScheme '{spec.konsole_color_scheme}'")
    if spec.shell not in allow.get("shells", []):
        errors.append(f"Unsupported shell '{spec.shell}'")

    allowed_apps = set(allow.get("apps", []))
    bad_apps = [a for a in spec.apps if a not in allowed_apps]
    if bad_apps:
        errors.append(f"Disallowed Tier-1 apps: {', '.join(bad_apps)}")

    return errors


def _index_units(catalog: dict[str, Any]) -> dict[str, dict[str, dict[str, Any]]]:
    return {
        cat_key: {u["id"]: u for u in catalog.get(cat_key, [])}
        for cat_key in (
            "platforms",
            "machines",
            "quirks",
            "compute",
            "modules",
            "profiles",
            "art",
            "diskLayouts",
        )
    }


def system_for_platform(platform_id: str, catalog: dict[str, Any] | None = None) -> str:
    if catalog is not None:
        for p in catalog.get("platforms", []):
            if p.get("id") == platform_id and p.get("system"):
                return str(p["system"])
    if platform_id.startswith("aarch64") or platform_id == "apple-silicon":
        return "aarch64-linux"
    return "x86_64-linux"


def platform_family_for(platform_id: str, catalog: dict[str, Any] | None = None) -> str:
    if catalog is not None:
        for p in catalog.get("platforms", []):
            if p.get("id") == platform_id and p.get("family"):
                return str(p["family"])
    if platform_id == "apple-silicon":
        return "apple-silicon"
    if platform_id.startswith("aarch64"):
        return "aarch64"
    return "amd64"


def validate_blueprint_spec(
    spec: BlueprintSpec | dict[str, Any],
    catalog: dict[str, Any],
    tier1_art_exists: bool = False,
) -> ValidationResponse:
    if isinstance(spec, dict):
        spec = BlueprintSpec.model_validate(spec)

    idx = _index_units(catalog)
    errors: list[str] = []
    selected_units: list[dict[str, Any]] = []

    p = idx["platforms"].get(spec.platform)
    resolved_system = system_for_platform(spec.platform, catalog)
    platform_family = platform_family_for(spec.platform, catalog)
    allow_auto_install = True
    if not p:
        errors.append(f"Unknown platform '{spec.platform}'")
    else:
        selected_units.append(p)
        resolved_system = str(p.get("system", resolved_system))
        platform_family = str(p.get("family", platform_family))
        allow_auto_install = bool(p.get("allowAutoInstall", True))

    machine_quirks: list[str] = []
    if spec.machine:
        m = idx["machines"].get(spec.machine)
        if not m:
            errors.append(f"Unknown machine '{spec.machine}'")
        else:
            selected_units.append(m)
            machine_quirks = list(m.get("quirks", []))

    effective_quirks: list[str] = []
    for qid in machine_quirks + list(spec.quirks):
        if qid not in effective_quirks:
            effective_quirks.append(qid)
    for qid in effective_quirks:
        q = idx["quirks"].get(qid)
        if not q:
            errors.append(f"Unknown quirk '{qid}'")
        else:
            selected_units.append(q)

    for cid in dict.fromkeys(spec.compute):
        c = idx["compute"].get(cid)
        if not c:
            errors.append(f"Unknown compute stack '{cid}'")
        else:
            selected_units.append(c)

    prof = idx["profiles"].get(spec.profile)
    prof_mods: list[str] = ["core"]
    default_art: str | None = None
    if not prof:
        errors.append(f"Unknown profile '{spec.profile}'")
    else:
        selected_units.append(prof)
        prof_mods.extend(prof.get("modules", []))
        default_art = prof.get("defaultArt")

    effective_modules: list[str] = []
    for mid in prof_mods + list(spec.modules):
        if mid not in effective_modules:
            effective_modules.append(mid)
    for mid in effective_modules:
        mod = idx["modules"].get(mid)
        if not mod:
            errors.append(f"Unknown module '{mid}'")
        else:
            selected_units.append(mod)

    if spec.tier1_art_id:
        if not tier1_art_exists:
            errors.append(f"Unknown Tier-1 community art '{spec.tier1_art_id}'")
    else:
        art_id = spec.art or default_art
        if art_id:
            a = idx["art"].get(art_id)
            if not a:
                errors.append(f"Unknown art pack '{art_id}'")
            else:
                selected_units.append(a)

    dl = idx["diskLayouts"].get(spec.disk_layout)
    if not dl:
        errors.append(f"Unknown disk layout '{spec.disk_layout}'")
    else:
        selected_units.append(dl)

    selected_ids = {u["id"] for u in selected_units}
    for u in selected_units:
        for req in u.get("requires", []):
            if req not in selected_ids:
                errors.append(f"'{u['id']}' requires '{req}'")
        for conf in u.get("conflicts", []):
            if conf in selected_ids:
                errors.append(f"'{u['id']}' conflicts with '{conf}'")
        unit_platforms = u.get("platforms") or []
        if unit_platforms and resolved_system not in unit_platforms:
            errors.append(
                f"'{u['id']}' does not support platform system '{resolved_system}' "
                f"(supported: {', '.join(unit_platforms)})"
            )

    max_cache = "nixos-cache"
    for u in selected_units:
        cp = u.get("cachePolicy", "nixos-cache")
        if CACHE_SEVERITY.get(cp, 0) > CACHE_SEVERITY.get(max_cache, 0):
            max_cache = cp

    return ValidationResponse(
        valid=len(errors) == 0,
        errors=errors,
        effectiveModules=effective_modules,
        effectiveQuirks=effective_quirks,
        cachePolicy=max_cache,
        system=resolved_system,
        platformFamily=platform_family,
        allowAutoInstall=allow_auto_install,
    )


def render_blueprint_flake(
    spec: BlueprintSpec | dict[str, Any],
    hostname: str = "ournix-host",
    username: str = "brian",
    flake_url: str = "github:ortusnova/ournix",
    tier1_art: dict[str, Any] | None = None,
    catalog: dict[str, Any] | None = None,
) -> str:
    if isinstance(spec, dict):
        spec = BlueprintSpec.model_validate(spec)

    resolved_system = system_for_platform(spec.platform, catalog)

    def nix_list(items: list[str]) -> str:
        if not items:
            return "[ ]"
        return "[ " + " ".join(json.dumps(x) for x in items) + " ]"

    machine_expr = json.dumps(spec.machine) if spec.machine else "null"
    art_expr = json.dumps(spec.art) if (spec.art and not tier1_art) else "null"
    tier1_expr = (
        "builtins.fromJSON (builtins.readFile ./tier1-art.json)"
        if tier1_art
        else "null"
    )

    return f'''{{
  description = "Ournix blueprint configuration ({hostname})";

  inputs.ournix.url = {json.dumps(flake_url)};

  outputs = {{ ournix, ... }}: {{
    nixosConfigurations.{hostname} = ournix.lib.mkSystem {{
      system = {json.dumps(resolved_system)};
      hostname = {json.dumps(hostname)};
      platform = {json.dumps(spec.platform)};
      machine = {machine_expr};
      quirks = {nix_list(spec.quirks)};
      compute = {nix_list(spec.compute)};
      profile = {json.dumps(spec.profile)};
      art = {art_expr};
      tier1Art = {tier1_expr};
      modules = {nix_list(spec.modules)};
      diskLayout = {json.dumps(spec.disk_layout)};
      diskDevices = {{ root = "/dev/disk/by-id/REPLACE_ME"; }};
      users.{username} = {{
        initialPassword = "changeme";
        sshKeys = [ ];
      }};
    }};
  }};
}}
'''
