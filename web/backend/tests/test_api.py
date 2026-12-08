from __future__ import annotations

import os
from pathlib import Path

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import text

from ournix_api.db import engine, init_db
from ournix_api.main import app


@pytest.fixture(autouse=True)
def reset_db():
    init_db()
    with engine.begin() as conn:
        conn.execute(
            text("TRUNCATE TABLE blueprints, art_packs, hardware_submissions RESTART IDENTITY CASCADE")
        )
    yield


@pytest.fixture()
def client(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> TestClient:
    iso_dir = tmp_path / "isos"
    iso_dir.mkdir()
    (iso_dir / "ournix-generic-test.iso").write_bytes(b"ISO9660_DUMMY_PAYLOAD")
    monkeypatch.setenv("OURNIX_ISO_DIR", str(iso_dir))
    monkeypatch.setenv("OURNIX_CACHE_URL", "http://127.0.0.1:8085")
    monkeypatch.setenv("OURNIX_CACHE_PUBKEY", "ournix-local-1:TESTKEY==")
    with TestClient(app) as c:
        yield c


def test_health_and_catalog(client: TestClient) -> None:
    r = client.get("/api/health")
    assert r.status_code == 200
    assert r.json()["status"] == "ok"
    assert r.json()["quirksCount"] >= 6

    c = client.get("/api/catalog")
    assert c.status_code == 200
    data = c.json()
    assert len(data["quirks"]) >= 6
    assert len(data["profiles"]) >= 3
    assert "tier1Allowlist" in data


def test_blueprint_lifecycle_and_conflict_validation(client: TestClient) -> None:
    # Conflict should fail validation
    bad = client.post(
        "/api/blueprints",
        json={
            "name": "Conflicting GPU",
            "spec": {
                "platform": "x86_64-systemd-boot",
                "profile": "workstation-dev",
                "compute": ["nvidia-vulkan", "nvidia-cuda"],
                "diskLayout": "single-disk-btrfs",
            },
        },
    )
    assert bad.status_code == 422

    # Valid blueprint creation
    ok = client.post(
        "/api/blueprints",
        json={
            "name": "E2E Inference Node",
            "description": "Headless inference test",
            "author": "brian",
            "tags": ["server", "e2e"],
            "spec": {
                "platform": "x86_64-grub-vm",
                "machine": "vm",
                "profile": "headless-server",
                "art": "minimal-terminal",
                "compute": ["amd-vulkan"],
                "modules": [],
                "diskLayout": "single-disk-ext4",
            },
        },
    )
    assert ok.status_code == 201, ok.text
    bp = ok.json()
    code = bp["shortCode"]
    assert len(code) == 6
    assert bp["validation"]["valid"] is True
    assert bp["validation"]["cachePolicy"] == "nixos-cache"
    assert "nixosConfigurations.ournix-host" in bp["flakeNix"]

    # Fetch by short code
    fetched = client.get(f"/api/blueprints/{code}")
    assert fetched.status_code == 200
    assert fetched.json()["downloadsCount"] == 1

    # Raw flake.nix endpoint
    flake_resp = client.get(f"/api/blueprints/{code}/flake.nix")
    assert flake_resp.status_code == 200
    assert "headless-server" in flake_resp.text

    # Fork blueprint
    fork_resp = client.post(f"/api/blueprints/{code}/fork", json={"author": "alice"})
    assert fork_resp.status_code == 201
    assert fork_resp.json()["shortCode"] != code
    assert "(Fork)" in fork_resp.json()["name"]


def test_tier1_art_pack_allowlist_and_blueprint_integration(client: TestClient) -> None:
    # Reject disallowed package
    bad_art = client.post(
        "/api/art",
        json={
            "id": "bad-pack",
            "name": "Evil Pack",
            "desktop": "plasma6",
            "apps": ["arbitrary-unlisted-pkg"],
        },
    )
    assert bad_art.status_code == 422

    # Create valid Tier-1 Art Pack
    good_art = client.post(
        "/api/art",
        json={
            "id": "nordic-breeze",
            "name": "Nordic Breeze",
            "description": "Cool blue-slate Plasma setup",
            "author": "brian",
            "desktop": "plasma6",
            "colorScheme": "BreezeDark",
            "theme": "breeze-dark",
            "iconTheme": "breeze-dark",
            "fontMono": "JetBrainsMono Nerd Font",
            "fontUi": "Noto Sans",
            "konsoleColorScheme": "GreenOnBlack",
            "shell": "zsh-bullet-train",
            "palette": ["#2e3440", "#3b4252", "#88c0d0", "#a3be8c"],
            "apps": ["firefox", "alacritty", "konsole"],
        },
    )
    assert good_art.status_code == 201, good_art.text

    # Catalog now surfaces communityArt
    cat = client.get("/api/catalog").json()
    assert any(a["id"] == "nordic-breeze" for a in cat["communityArt"])

    # Create blueprint referencing tier1ArtId
    bp_resp = client.post(
        "/api/blueprints",
        json={
            "name": "Nordic Workstation",
            "spec": {
                "platform": "x86_64-systemd-boot",
                "profile": "workstation-dev",
                "tier1ArtId": "nordic-breeze",
                "diskLayout": "single-disk-btrfs",
            },
        },
    )
    assert bp_resp.status_code == 201, bp_resp.text
    bp = bp_resp.json()
    assert bp["tier1Art"]["id"] == "nordic-breeze"
    assert "builtins.fromJSON" in bp["flakeNix"]


def test_hardware_submissions_and_iso_endpoints(client: TestClient) -> None:
    sub = client.post(
        "/api/hardware-submissions",
        json={
            "sysVendor": "LENOVO",
            "productName": "21KWS3UJ00",
            "pciIds": ["8086:272b", "10de:2838"],
            "matchedMachine": "thinkpad-p1-gen7",
            "matchedQuirks": ["intel-wifi7-disable-be", "nvidia-rtd3-laptop"],
        },
    )
    assert sub.status_code == 201

    isos = client.get("/api/isos")
    assert isos.status_code == 200
    assert len(isos.json()) == 1
    fname = isos.json()[0]["filename"]

    dl = client.get(f"/api/isos/{fname}")
    assert dl.status_code == 200
    assert dl.content == b"ISO9660_DUMMY_PAYLOAD"

    cache = client.get("/api/cache-info")
    assert cache.status_code == 200
    assert cache.json()["cacheUrl"] == "http://127.0.0.1:8085"


def test_multi_arch_platforms_and_cross_arch_validation(client: TestClient) -> None:
    cat = client.get("/api/catalog").json()
    families = {p["family"] for p in cat["platforms"]}
    assert {"amd64", "aarch64", "apple-silicon"}.issubset(families)

    # Valid ARM64 VM blueprint
    arm_resp = client.post(
        "/api/blueprints",
        json={
            "name": "ARM64 Headless VM",
            "spec": {
                "platform": "aarch64-grub-vm",
                "machine": "vm",
                "profile": "headless-server",
                "art": "minimal-terminal",
                "diskLayout": "single-disk-ext4",
            },
        },
    )
    assert arm_resp.status_code == 201, arm_resp.text
    arm_bp = arm_resp.json()
    assert arm_bp["validation"]["system"] == "aarch64-linux"
    assert arm_bp["validation"]["platformFamily"] == "aarch64"
    assert arm_bp["validation"]["allowAutoInstall"] is True
    assert 'system = "aarch64-linux";' in arm_bp["flakeNix"]

    # Valid Apple Silicon workstation blueprint (auto-install disabled)
    mac_resp = client.post(
        "/api/blueprints",
        json={
            "name": "M2 Asahi Workstation",
            "spec": {
                "platform": "apple-silicon",
                "machine": "apple-silicon-mac",
                "quirks": ["apple-hid-pc-layout"],
                "compute": ["apple-asahi-vulkan"],
                "profile": "workstation-dev",
                "art": "midnight-plasma",
                "diskLayout": "single-disk-btrfs",
            },
        },
    )
    assert mac_resp.status_code == 201, mac_resp.text
    mac_bp = mac_resp.json()
    assert mac_bp["validation"]["system"] == "aarch64-linux"
    assert mac_bp["validation"]["platformFamily"] == "apple-silicon"
    assert mac_bp["validation"]["allowAutoInstall"] is False
    assert 'system = "aarch64-linux";' in mac_bp["flakeNix"]

    # Cross-arch mismatch rejected (x86_64-only compute on aarch64 platform)
    bad_arch = client.post(
        "/api/blueprints",
        json={
            "name": "Invalid ARM CUDA",
            "spec": {
                "platform": "aarch64-systemd-boot",
                "profile": "headless-server",
                "compute": ["nvidia-cuda"],
                "diskLayout": "single-disk-ext4",
            },
        },
    )
    assert bad_arch.status_code == 422
    assert any("aarch64-linux" in msg for msg in bad_arch.json()["detail"])
