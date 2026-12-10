from __future__ import annotations

import json
import os
import re
from functools import lru_cache
from pathlib import Path
from typing import Any

from ournix_api.schemas import (
    DEFAULT_PALETTE,
    BlueprintSpec,
    Tier1ArtCreate,
    Tier1ThemeCreate,
    ValidationResponse,
)

CACHE_SEVERITY = {
    "nixos-cache": 0,
    "homelab-cache": 1,
    "local-build": 2,
}

HEX_RE = re.compile(r"^#[0-9a-fA-F]{6}$")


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
            "wms",
            "shells",
            "themes",
            "art",
            "diskLayouts",
        )
    }


def is_shell_compatible(
    shell_unit: dict[str, Any], wm_id: str, wms_index: dict[str, dict[str, Any]]
) -> bool:
    wm_unit = wms_index.get(wm_id, {})
    wm_family = wm_unit.get("family") or wm_id
    compat = shell_unit.get("compatibleWms", [])
    return wm_id in compat or wm_family in compat


def theme_swatches(palette: dict[str, str]) -> list[str]:
    merged = {**DEFAULT_PALETTE, **palette}
    return [merged["bg"], merged["surface"], merged["accent"], merged["accent2"]]


def validate_tier1_theme(spec: Tier1ThemeCreate, catalog: dict[str, Any]) -> list[str]:
    allow = catalog.get("tier1ThemeAllowlist") or catalog.get("tier1Allowlist", {})
    errors: list[str] = []

    if spec.polarity not in allow.get("polarities", ["dark", "light"]):
        errors.append(f"Unsupported polarity '{spec.polarity}'")
    for key in DEFAULT_PALETTE:
        val = spec.palette.get(key, DEFAULT_PALETTE[key])
        if not HEX_RE.match(val):
            errors.append(f"Invalid hex color '{val}' for palette.{key}")

    fonts = allow.get("fonts", [])
    if spec.font_ui not in fonts:
        errors.append(f"Unsupported fontUi '{spec.font_ui}'")
    if spec.font_mono not in fonts:
        errors.append(f"Unsupported fontMono '{spec.font_mono}'")
    if spec.icon_theme not in allow.get("iconThemes", []):
        errors.append(f"Unsupported iconTheme '{spec.icon_theme}'")
    if spec.cursor_theme not in allow.get("cursorThemes", ["breeze_cursors"]):
        errors.append(f"Unsupported cursorTheme '{spec.cursor_theme}'")
    if spec.kde_color_scheme not in allow.get("kdeColorSchemes", ["BreezeDark", "BreezeLight"]):
        errors.append(f"Unsupported kdeColorScheme '{spec.kde_color_scheme}'")
    if spec.kde_theme not in allow.get("kdeThemes", ["breeze-dark", "breeze-light", "default"]):
        errors.append(f"Unsupported kdeTheme '{spec.kde_theme}'")
    if spec.konsole_color_scheme not in allow.get("konsoleColorSchemes", []):
        errors.append(f"Unsupported konsoleColorScheme '{spec.konsole_color_scheme}'")
    return errors


def validate_tier1_art(
    spec: Tier1ArtCreate,
    catalog: dict[str, Any],
    tier1_theme_exists: bool = False,
) -> list[str]:
    allow = catalog.get("tier1Allowlist", {})
    idx = _index_units(catalog)
    errors: list[str] = []

    # Composable Community Art Composition path (wm + compatible shell + theme/tier1ThemeId)
    if spec.wm is not None:
        wm_unit = idx["wms"].get(spec.wm)
        if not wm_unit:
            errors.append(f"Unknown window manager '{spec.wm}'")
        if not spec.shell or spec.shell not in idx["shells"]:
            errors.append(f"Unknown shell '{spec.shell}'")
        elif wm_unit and not is_shell_compatible(idx["shells"][spec.shell], spec.wm, idx["wms"]):
            compat = ", ".join(idx["shells"][spec.shell].get("compatibleWms", []))
            errors.append(
                f"Shell '{spec.shell}' is incompatible with WM '{spec.wm}' (compatible: {compat})"
            )

        if spec.tier1_theme_id:
            if not tier1_theme_exists:
                errors.append(f"Unknown Tier-1 community theme '{spec.tier1_theme_id}'")
        elif spec.theme_id:
            if spec.theme_id not in idx["themes"]:
                errors.append(f"Unknown visual theme '{spec.theme_id}'")
    else:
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
        allowed_shell_presets = allow.get("shellsPreset") or allow.get(
            "shells", ["zsh-bullet-train", "zsh-minimal"]
        )
        if spec.shell and spec.shell not in allowed_shell_presets:
            errors.append(f"Unsupported shell preset '{spec.shell}'")

    allowed_apps = set(allow.get("apps", []))
    bad_apps = [a for a in spec.apps if a not in allowed_apps]
    if bad_apps:
        errors.append(f"Disallowed Tier-1 apps: {', '.join(bad_apps)}")

    for url in spec.screenshots:
        if len(url) > 512 or not url.startswith(
            ("/screenshots/", "/api/uploads/", "https://", "http://")
        ):
            errors.append(
                f"Invalid screenshot URL '{url}': must be an uploaded /api/uploads/ path or http(s) URL"
            )

    return errors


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
    tier1_theme_exists: bool = False,
    community_art_spec: dict[str, Any] | None = None,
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

    effective_wm: str | None = None
    effective_shell: str | None = None
    effective_theme: str | None = None

    is_legacy_tier1_art = bool(
        spec.tier1_art_id
        and (community_art_spec is None or community_art_spec.get("wm") is None)
    )

    if is_legacy_tier1_art:
        if not tier1_art_exists:
            errors.append(f"Unknown Tier-1 community art '{spec.tier1_art_id}'")
    else:
        art_unit: dict[str, Any] | None = None
        if spec.tier1_art_id:
            if not tier1_art_exists:
                errors.append(f"Unknown community art pack '{spec.tier1_art_id}'")
            else:
                art_unit = community_art_spec
        else:
            art_id = (
                spec.art
                if spec.art is not None
                else (default_art if spec.wm is None and spec.shell is None else None)
            )
            if art_id:
                art_unit = idx["art"].get(art_id)
                if not art_unit:
                    errors.append(f"Unknown art pack '{art_id}'")

        wm_id = spec.wm or (art_unit.get("wm") if art_unit else None) or "none"
        shell_id = spec.shell or (art_unit.get("shell") if art_unit else None) or "terminal-tmux-zsh"

        if spec.tier1_theme_id:
            if not tier1_theme_exists:
                errors.append(f"Unknown Tier-1 community theme '{spec.tier1_theme_id}'")
            effective_theme = spec.tier1_theme_id
        elif spec.theme:
            effective_theme = spec.theme
        elif art_unit and art_unit.get("tier1ThemeId"):
            effective_theme = art_unit.get("tier1ThemeId")
        elif art_unit and (art_unit.get("theme") or art_unit.get("themeId")):
            effective_theme = art_unit.get("theme") or art_unit.get("themeId")
        else:
            effective_theme = "midnight-breeze"

        effective_wm = wm_id
        effective_shell = shell_id

        wm_unit = idx["wms"].get(wm_id) if idx["wms"] else None
        if idx["wms"]:
            if not wm_unit:
                errors.append(f"Unknown window manager '{wm_id}'")
            else:
                selected_units.append(wm_unit)

        shell_unit = idx["shells"].get(shell_id) if idx["shells"] else None
        if idx["shells"]:
            if not shell_unit:
                errors.append(f"Unknown shell '{shell_id}'")
            else:
                selected_units.append(shell_unit)
                if wm_unit and not is_shell_compatible(shell_unit, wm_id, idx["wms"]):
                    compat = ", ".join(shell_unit.get("compatibleWms", []))
                    errors.append(
                        f"Shell '{shell_id}' is incompatible with WM '{wm_id}' "
                        f"(compatible WMs: {compat})"
                    )

        use_tier1_theme = bool(
            spec.tier1_theme_id or (art_unit and art_unit.get("tier1ThemeId"))
        )
        if not use_tier1_theme and idx["themes"] and effective_theme:
            th_unit = idx["themes"].get(effective_theme)
            if not th_unit:
                errors.append(f"Unknown visual theme '{effective_theme}'")
            else:
                selected_units.append(th_unit)

        if art_unit and "cachePolicy" in art_unit:
            if spec.wm is None or spec.wm == art_unit.get("wm"):
                selected_units.append(art_unit)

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
        effectiveWm=effective_wm,
        effectiveShell=effective_shell,
        effectiveTheme=effective_theme,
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
    tier1_theme: dict[str, Any] | None = None,
    catalog: dict[str, Any] | None = None,
) -> str:
    if isinstance(spec, dict):
        spec = BlueprintSpec.model_validate(spec)

    resolved_system = system_for_platform(spec.platform, catalog)

    def nix_list(items: list[str]) -> str:
        if not items:
            return "[ ]"
        return "[ " + " ".join(json.dumps(x) for x in items) + " ]"

    is_composable_comm_art = bool(tier1_art and tier1_art.get("wm"))
    eff_wm = spec.wm or (tier1_art.get("wm") if is_composable_comm_art else None)
    eff_shell = spec.shell or (tier1_art.get("shell") if is_composable_comm_art else None)
    eff_theme = spec.theme or (
        tier1_art.get("themeId") if is_composable_comm_art else None
    )

    machine_expr = json.dumps(spec.machine) if spec.machine else "null"
    art_expr = json.dumps(spec.art) if (spec.art and not tier1_art) else "null"
    wm_expr = json.dumps(eff_wm) if eff_wm else "null"
    shell_expr = json.dumps(eff_shell) if eff_shell else "null"
    theme_expr = json.dumps(eff_theme) if (eff_theme and not tier1_theme) else "null"
    tier1_expr = (
        "builtins.fromJSON (builtins.readFile ./tier1-art.json)"
        if (tier1_art and not is_composable_comm_art)
        else "null"
    )
    tier1_theme_expr = (
        "builtins.fromJSON (builtins.readFile ./tier1-theme.json)"
        if tier1_theme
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
      wm = {wm_expr};
      shell = {shell_expr};
      theme = {theme_expr};
      tier1Theme = {tier1_theme_expr};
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
