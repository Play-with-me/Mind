"""
Fetch 6 small CC0-1.0 1K JPG PBR material packs from ambientCG (API v2, v3 fallback)
into tools/blender_forge/_cache_pbr/ for Blender Cycles BOX-projected roughness/bump/color.

Usage:
  python tools/blender_forge/fetch_ambientcg.py
"""
from __future__ import annotations

import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import zipfile
from pathlib import Path

CACHE_DIR = Path(__file__).resolve().parent / "_cache_pbr"
INDEX_PATH = CACHE_DIR / "index.json"
USER_AGENT = "MInd-AssetForge/3.0 (CC0 PBR Fetcher; Godot/Blender)"
MAX_TOTAL_SECONDS = 45.0
PER_REQ_TIMEOUT = 12.0

# 6 target slots: (role, query keywords, preferred explicit asset IDs)
SLOTS = [
    ("basalt_rock", ["rock dark", "basalt", "ground rock"], ["Rock030", "Rock035", "Rock029", "Ground037"]),
    ("concrete_slate", ["concrete plates", "concrete", "slate"], ["Concrete034", "Concrete022", "Concrete031", "Tiles074"]),
    ("metal_plates", ["metal plates", "brushed metal", "metal scratched"], ["MetalPlates006", "MetalPlates004", "Metal032", "Metal009"]),
    ("desert_crust", ["desert", "sand ground", "cracked earth"], ["Ground054", "Ground033", "Sand002", "Ground029"]),
    ("volcanic_rock", ["volcanic", "lava", "dark rock"], ["Lava004", "Rock051", "Rock020", "Rock028"]),
    ("glacial_ice", ["ice", "snow", "glacier"], ["Ice003", "Ice002", "Snow006", "Snow004"]),
]

KEEP_MAP_TOKENS = ("_Color.", "_Roughness.", "_Displacement.", "_AmbientOcclusion.", "_Metalness.")


def _http_get_json(url: str, timeout: float) -> dict:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT, "Accept": "application/json"})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode("utf-8"))


def _http_download(url: str, dst: Path, timeout: float) -> int:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    total = 0
    with urllib.request.urlopen(req, timeout=timeout) as resp, open(dst, "wb") as f:
        while True:
            chunk = resp.read(65536)
            if not chunk:
                break
            f.write(chunk)
            total += len(chunk)
    return total


def _pick_1k_jpg_url(asset: dict) -> tuple[str | None, int]:
    dl_folders = asset.get("downloadFolders") or {}
    default_dl = dl_folders.get("default") or {}
    dl_filetypes = default_dl.get("downloadFiletypeCategories") or {}
    zip_cat = dl_filetypes.get("zip") or {}
    downloads = zip_cat.get("downloads") or []
    for item in downloads:
        attr = str(item.get("attribute") or "")
        if attr.upper() == "1K-JPG":
            url = item.get("downloadLink") or item.get("fullDownloadPath")
            size = int(item.get("size") or 0)
            if url:
                return url, size
    return None, 0


def _query_asset(role: str, keywords: list[str], preferred_ids: list[str], deadline: float) -> tuple[str, str, int, str] | None:
    """Returns (asset_id, url, expected_size, short_desc) or None."""
    # Try preferred explicit IDs first via v2 API (fast & deterministic!)
    for aid in preferred_ids:
        rem = deadline - time.monotonic()
        if rem < 2.0:
            return None
        params = urllib.parse.urlencode({
            "id": aid,
            "type": "Material",
            "include": "downloadData",
            "limit": "1",
        })
        for api_ver in ("v2", "v3"):
            try:
                url = f"https://ambientCG.com/api/{api_ver}/full_json?{params}"
                data = _http_get_json(url, timeout=min(PER_REQ_TIMEOUT, rem))
                found = data.get("foundAssets") or []
                if found:
                    asset = found[0]
                    dl_url, sz = _pick_1k_jpg_url(asset)
                    if dl_url:
                        desc = str(asset.get("description") or asset.get("shortLink") or aid)
                        return asset.get("assetId", aid), dl_url, sz, desc
            except Exception:
                continue

    # Fallback keyword search
    for kw in keywords:
        rem = deadline - time.monotonic()
        if rem < 2.0:
            return None
        params = urllib.parse.urlencode({
            "q": kw,
            "type": "Material",
            "sort": "Popular",
            "include": "downloadData",
            "limit": "5",
        })
        try:
            url = f"https://ambientCG.com/api/v2/full_json?{params}"
            data = _http_get_json(url, timeout=min(PER_REQ_TIMEOUT, rem))
            for asset in data.get("foundAssets") or []:
                dl_url, sz = _pick_1k_jpg_url(asset)
                if dl_url:
                    aid = asset.get("assetId", "unknown")
                    desc = str(asset.get("description") or aid)
                    return aid, dl_url, sz, desc
        except Exception:
            continue
    return None


def _extract_maps(zip_path: Path, out_dir: Path, asset_id: str) -> dict[str, str]:
    out_dir.mkdir(parents=True, exist_ok=True)
    maps: dict[str, str] = {}
    with zipfile.ZipFile(zip_path, "r") as zf:
        for name in zf.namelist():
            base = os.path.basename(name)
            if not base.lower().endswith((".jpg", ".jpeg", ".png")):
                continue
            key = None
            for tok in KEEP_MAP_TOKENS:
                if tok.lower() in base.lower():
                    key = tok.strip("_.").lower()
                    break
            if key is None:
                continue
            target = out_dir / f"{asset_id}_{key}.jpg"
            with zf.open(name) as src, open(target, "wb") as dst:
                dst.write(src.read())
            maps[key] = str(target.relative_to(CACHE_DIR)).replace("\\", "/")
    return maps


def main() -> int:
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    t_start = time.monotonic()
    deadline = t_start + MAX_TOTAL_SECONDS

    existing: dict[str, dict] = {}
    if INDEX_PATH.exists():
        try:
            old = json.loads(INDEX_PATH.read_text(encoding="utf-8"))
            for item in old.get("materials", []):
                role = item.get("role")
                maps = item.get("maps") or {}
                if role and maps and all((CACHE_DIR / p).exists() for p in maps.values()):
                    existing[role] = item
        except Exception:
            pass

    results: list[dict] = []
    for role, keywords, preferred in SLOTS:
        if role in existing:
            item = existing[role]
            print(f"[CACHE] {role:<16} -> {item['asset_id']} (already extracted: {list(item['maps'].keys())})")
            results.append(item)
            continue

        rem = deadline - time.monotonic()
        if rem < 2.0:
            print(f"[SKIP]  {role:<16} -> timeout budget reached ({MAX_TOTAL_SECONDS:.0f}s)")
            continue

        info = _query_asset(role, keywords, preferred, deadline)
        if info is None:
            print(f"[MISS]  {role:<16} -> could not resolve CC0 asset from ambientCG")
            continue

        asset_id, dl_url, expected_sz, desc = info
        zip_path = CACHE_DIR / f"{asset_id}_1K-JPG.zip"
        try:
            rem = max(3.0, deadline - time.monotonic())
            sz = _http_download(dl_url, zip_path, timeout=min(PER_REQ_TIMEOUT, rem))
            role_dir = CACHE_DIR / role
            maps = _extract_maps(zip_path, role_dir, asset_id)
            try:
                zip_path.unlink()
            except OSError:
                pass
            if not maps:
                print(f"[WARN]  {role:<16} -> {asset_id} extracted 0 usable maps")
                continue
            entry = {
                "role": role,
                "asset_id": asset_id,
                "source": "ambientCG",
                "license": "CC0-1.0",
                "url": f"https://ambientcg.com/view?id={asset_id}",
                "download_url": dl_url,
                "zip_bytes": sz,
                "description": desc,
                "maps": maps,
            }
            results.append(entry)
            print(f"[OK]    {role:<16} -> {asset_id:<16} ({sz / 1024:.0f} KB zip) maps={list(maps.keys())}")
        except Exception as exc:
            print(f"[FAIL]  {role:<16} -> {asset_id}: {exc}")
            if zip_path.exists():
                try:
                    zip_path.unlink()
                except OSError:
                    pass

    index = {
        "fetched_at_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "license_policy": "CC0-1.0 (Public Domain)",
        "elapsed_s": round(time.monotonic() - t_start, 2),
        "materials": results,
    }
    INDEX_PATH.write_text(json.dumps(index, indent=2), encoding="utf-8")
    print(f"[DONE]  Fetched {len(results)}/{len(SLOTS)} CC0 PBR packs in {index['elapsed_s']:.2f}s -> {INDEX_PATH}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
