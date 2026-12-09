from __future__ import annotations

from datetime import datetime
from typing import Any

from pydantic import BaseModel, ConfigDict, Field


class CamelModel(BaseModel):
    model_config = ConfigDict(populate_by_name=True)


DEFAULT_PALETTE: dict[str, str] = {
    "bg": "#1b1e20",
    "surface": "#232629",
    "fg": "#fcfcfc",
    "muted": "#9aa5b1",
    "accent": "#3daee9",
    "accent2": "#2980b9",
    "success": "#2ecc71",
    "warning": "#f1c40f",
    "urgent": "#e74c3c",
}


class Tier1ThemeCreate(CamelModel):
    id: str = Field(..., pattern=r"^[a-z0-9][a-z0-9-]{1,62}$")
    name: str = Field(..., min_length=2, max_length=120)
    description: str = Field(default="", max_length=1000)
    author: str = Field(default="community", min_length=1, max_length=64)
    polarity: str = "dark"
    palette: dict[str, str] = Field(default_factory=lambda: dict(DEFAULT_PALETTE))
    font_ui: str = Field(default="Noto Sans", alias="fontUi")
    font_mono: str = Field(default="JetBrainsMono Nerd Font", alias="fontMono")
    icon_theme: str = Field(default="breeze-dark", alias="iconTheme")
    cursor_theme: str = Field(default="breeze_cursors", alias="cursorTheme")
    rounding: int = Field(default=6, ge=0, le=32)
    kde_color_scheme: str = Field(default="BreezeDark", alias="kdeColorScheme")
    kde_theme: str = Field(default="breeze-dark", alias="kdeTheme")
    konsole_color_scheme: str = Field(default="GreenOnBlack", alias="konsoleColorScheme")


class Tier1ThemeResponse(CamelModel):
    id: str
    name: str
    description: str
    author: str
    polarity: str
    spec: dict[str, Any]
    preview_palette: list[str] = Field(alias="previewPalette")
    likes_count: int = Field(alias="likesCount")
    created_at: datetime = Field(alias="createdAt")


class Tier1ArtCreate(CamelModel):
    id: str = Field(..., pattern=r"^[a-z0-9][a-z0-9-]{1,62}$")
    name: str = Field(..., min_length=2, max_length=120)
    description: str = Field(default="", max_length=1000)
    author: str = Field(default="community", min_length=1, max_length=64)
    desktop: str = "plasma6"
    # Composable composition fields (preferred)
    wm: str | None = None
    shell: str | None = "zsh-bullet-train"
    theme_id: str | None = Field(default=None, alias="themeId")
    tier1_theme_id: str | None = Field(default=None, alias="tier1ThemeId")
    # Legacy Tier-1 inline tokens
    color_scheme: str = Field(default="BreezeDark", alias="colorScheme")
    theme: str = "breeze-dark"
    icon_theme: str = Field(default="breeze-dark", alias="iconTheme")
    font_mono: str = Field(default="JetBrainsMono Nerd Font", alias="fontMono")
    font_ui: str = Field(default="Noto Sans", alias="fontUi")
    konsole_color_scheme: str = Field(default="GreenOnBlack", alias="konsoleColorScheme")
    palette: list[str] = Field(default_factory=lambda: ["#1b1e20", "#232629", "#3daee9", "#2ecc71"])
    apps: list[str] = Field(default_factory=list)
    screenshots: list[str] = Field(default_factory=list, max_length=6)


class Tier1ArtResponse(CamelModel):
    id: str
    name: str
    description: str
    author: str
    desktop: str
    wm: str | None = None
    shell: str | None = None
    theme_id: str | None = Field(default=None, alias="themeId")
    tier1_theme_id: str | None = Field(default=None, alias="tier1ThemeId")
    spec: dict[str, Any]
    preview_palette: list[str] = Field(alias="previewPalette")
    screenshots: list[str] = Field(default_factory=list)
    likes_count: int = Field(alias="likesCount")
    created_at: datetime = Field(alias="createdAt")


class BlueprintSpec(CamelModel):
    platform: str = "x86_64-systemd-boot"
    machine: str | None = None
    quirks: list[str] = Field(default_factory=list)
    compute: list[str] = Field(default_factory=list)
    profile: str = "headless-server"
    art: str | None = None
    tier1_art_id: str | None = Field(default=None, alias="tier1ArtId")
    wm: str | None = None
    shell: str | None = None
    theme: str | None = None
    tier1_theme_id: str | None = Field(default=None, alias="tier1ThemeId")
    modules: list[str] = Field(default_factory=list)
    disk_layout: str = Field(default="single-disk-ext4", alias="diskLayout")


class BlueprintCreate(CamelModel):
    name: str = Field(..., min_length=2, max_length=120)
    description: str = Field(default="", max_length=2000)
    author: str = Field(default="anonymous", min_length=1, max_length=64)
    tags: list[str] = Field(default_factory=list)
    is_public: bool = Field(default=True, alias="isPublic")
    spec: BlueprintSpec


class BlueprintForkRequest(CamelModel):
    name: str | None = None
    author: str = "community"


class ValidationResponse(CamelModel):
    valid: bool
    errors: list[str]
    effective_modules: list[str] = Field(alias="effectiveModules")
    effective_quirks: list[str] = Field(alias="effectiveQuirks")
    effective_wm: str | None = Field(default=None, alias="effectiveWm")
    effective_shell: str | None = Field(default=None, alias="effectiveShell")
    effective_theme: str | None = Field(default=None, alias="effectiveTheme")
    cache_policy: str = Field(alias="cachePolicy")
    system: str = "x86_64-linux"
    platform_family: str = Field(default="amd64", alias="platformFamily")
    allow_auto_install: bool = Field(default=True, alias="allowAutoInstall")


class BlueprintResponse(CamelModel):
    id: str
    short_code: str = Field(alias="shortCode")
    name: str
    description: str
    author: str
    tags: list[str]
    is_public: bool = Field(alias="isPublic")
    forks_count: int = Field(alias="forksCount")
    downloads_count: int = Field(alias="downloadsCount")
    spec: dict[str, Any]
    tier1_art: dict[str, Any] | None = Field(default=None, alias="tier1Art")
    tier1_theme: dict[str, Any] | None = Field(default=None, alias="tier1Theme")
    validation: ValidationResponse
    flake_nix: str = Field(alias="flakeNix")
    created_at: datetime = Field(alias="createdAt")
    updated_at: datetime = Field(alias="updatedAt")


class HardwareSubmissionCreate(CamelModel):
    sys_vendor: str = Field(default="", alias="sysVendor")
    product_name: str = Field(default="", alias="productName")
    pci_ids: list[str] = Field(default_factory=list, alias="pciIds")
    matched_machine: str | None = Field(default=None, alias="matchedMachine")
    matched_quirks: list[str] = Field(default_factory=list, alias="matchedQuirks")


class HardwareSubmissionResponse(CamelModel):
    id: str
    sys_vendor: str = Field(alias="sysVendor")
    product_name: str = Field(alias="productName")
    pci_ids: list[str] = Field(alias="pciIds")
    matched_machine: str | None = Field(default=None, alias="matchedMachine")
    matched_quirks: list[str] = Field(alias="matchedQuirks")
    created_at: datetime = Field(alias="createdAt")
