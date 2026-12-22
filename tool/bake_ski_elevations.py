#!/usr/bin/env python3
"""Enrichit `assets/data/ski_resorts.json.gz` (v2) avec les altitudes pré-calculées
(départ/arrivée de toutes les pistes & remontées) et les échantillons topographiques
(altitude, pente °, exposition °) des pistes freeride, depuis les tuiles AWS Terrarium z=13.

Usage :
    python3 tool/bake_ski_elevations.py
"""

from __future__ import annotations

import concurrent.futures
import gzip
import io
import json
import math
import sys
import urllib.request
from pathlib import Path
from PIL import Image

ZOOM = 13
TILE_SIZE = 256
NO_ELEV = -9999
FREERIDE_DIFF_CODE = 4
TERRARIUM_URL = "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png"
CACHE_DIR = Path("/tmp/cime_terrarium_z13")


def decode_delta_coords(entry: list, start_idx: int) -> list[tuple[float, float]]:
    pair_count = (len(entry) - start_idx) // 2
    if pair_count < 2:
        return []
    pts: list[tuple[float, float]] = []
    lat_e6 = 0
    lon_e6 = 0
    for i in range(pair_count):
        dlat = entry[start_idx + i * 2]
        dlon = entry[start_idx + i * 2 + 1]
        lat_e6 = dlat if i == 0 else lat_e6 + dlat
        lon_e6 = dlon if i == 0 else lon_e6 + dlon
        pts.append((lat_e6 * 1e-6, lon_e6 * 1e-6))
    return pts


def lat_lng_to_tile_px(lat: float, lng: float, z: int = ZOOM) -> tuple[int, int, int, int]:
    n = 1 << z
    x_frac = (lng + 180.0) / 360.0 * n
    tx = int(math.floor(x_frac))
    px = max(0, min(TILE_SIZE - 1, int(math.floor((x_frac - tx) * TILE_SIZE))))

    lat_rad = math.radians(max(-85.0511, min(85.0511, lat)))
    y_frac = (1.0 - math.log(math.tan(lat_rad) + 1.0 / math.cos(lat_rad)) / math.pi) * 0.5 * n
    ty = int(math.floor(y_frac))
    py = max(0, min(TILE_SIZE - 1, int(math.floor((y_frac - ty) * TILE_SIZE))))
    return tx, ty, px, py


def meters_per_pixel(z: int, ty: int) -> float:
    n = float(1 << z)
    merc_n = math.pi * (1.0 - 2.0 * (ty + 0.5) / n)
    lat_rad = math.atan(math.sinh(merc_n))
    return max(0.5, min(50000.0, 156543.03392 * math.cos(lat_rad) / n))


def sample_freeride_coords(pts: list[tuple[float, float]], max_samples: int = 12) -> list[tuple[float, float]]:
    if not pts:
        return []
    if len(pts) == 1:
        return [pts[0]]
    is_closed = len(pts) >= 4 and pts[0] == pts[-1]
    if is_closed:
        c_lat = sum(p[0] for p in pts) / len(pts)
        c_lng = sum(p[1] for p in pts) / len(pts)
        out = [(c_lat, c_lng)]
        b_target = max_samples - 1
        for i in range(b_target):
            idx = min(len(pts) - 1, int(i * len(pts) / b_target))
            out.append(pts[idx])
        return out

    cum = [0.0] * len(pts)
    for i in range(1, len(pts)):
        dlat = (pts[i][0] - pts[i - 1][0]) * 111195.0
        dlon = (pts[i][1] - pts[i - 1][1]) * 78626.0
        cum[i] = cum[i - 1] + math.hypot(dlat, dlon)
    total = cum[-1]
    if total <= 1.0:
        return [pts[0], pts[-1]]

    out = []
    seg = 0
    for k in range(max_samples):
        d = total * (k / (max_samples - 1))
        while seg < len(pts) - 2 and cum[seg + 1] < d:
            seg += 1
        seg_len = cum[seg + 1] - cum[seg]
        t = max(0.0, min(1.0, (d - cum[seg]) / seg_len)) if seg_len > 0.0 else 0.0
        a, b = pts[seg], pts[seg + 1]
        out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    return out


def fetch_tile(tile: tuple[int, int]) -> tuple[tuple[int, int], list[float] | None]:
    tx, ty = tile
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    cache_file = CACHE_DIR / f"{ZOOM}_{tx}_{ty}.png"

    png_bytes: bytes | None = None
    if cache_file.exists():
        png_bytes = cache_file.read_bytes()
    else:
        url = TERRARIUM_URL.format(z=ZOOM, x=tx, y=ty)
        req = urllib.request.Request(url, headers={"User-Agent": "dev.cime.app/0.1.0"})
        for _ in range(3):
            try:
                with urllib.request.urlopen(req, timeout=15) as resp:
                    if resp.status == 200:
                        png_bytes = resp.read()
                        cache_file.write_bytes(png_bytes)
                        break
            except Exception:
                continue

    if not png_bytes:
        return tile, None

    img = Image.open(io.BytesIO(png_bytes)).convert("RGB")
    if img.size != (TILE_SIZE, TILE_SIZE):
        img = img.resize((TILE_SIZE, TILE_SIZE))
    raw = img.tobytes()
    grid = [0.0] * (TILE_SIZE * TILE_SIZE)
    for i in range(TILE_SIZE * TILE_SIZE):
        o = i * 3
        grid[i] = (raw[o] * 256.0 + raw[o + 1] + raw[o + 2] / 256.0) - 32768.0
    return tile, grid


def sample_terrain(
    grid: list[float], px: int, py: int, cell_size_m: float
) -> tuple[float, float, float] | None:
    center = grid[py * TILE_SIZE + px]
    if not math.isfinite(center) or center < -500.0 or center > 9000.0:
        return None

    max_idx = TILE_SIZE - 1

    def at(x: int, y: int) -> float:
        cx = 0 if x < 0 else (max_idx if x > max_idx else x)
        cy = 0 if y < 0 else (max_idx if y > max_idx else y)
        v = grid[cy * TILE_SIZE + cx]
        return v if (-500.0 <= v <= 9000.0) else center

    a = at(px - 1, py - 1)
    b = at(px, py - 1)
    c = at(px + 1, py - 1)
    d = at(px - 1, py)
    f = at(px + 1, py)
    g = at(px - 1, py + 1)
    h = at(px, py + 1)
    i = at(px + 1, py + 1)

    inv_dx = 1.0 / (4.0 * cell_size_m) if (px == 0 or px == max_idx) else 1.0 / (8.0 * cell_size_m)
    inv_dy = 1.0 / (4.0 * cell_size_m) if (py == 0 or py == max_idx) else 1.0 / (8.0 * cell_size_m)
    dzdx = ((c + 2.0 * f + i) - (a + 2.0 * d + g)) * inv_dx
    dzdy = ((g + 2.0 * h + i) - (a + 2.0 * b + c)) * inv_dy

    slope_deg = math.degrees(math.atan(math.hypot(dzdx, dzdy)))
    aspect_deg = (math.degrees(math.atan2(-dzdx, dzdy)) + 360.0) % 360.0
    return center, slope_deg, aspect_deg


def main() -> int:
    root = Path(__file__).resolve().parent.parent
    asset_path = root / "assets" / "data" / "ski_resorts.json.gz"
    if not asset_path.exists():
        print(f"Introuvable: {asset_path}", file=sys.stderr)
        return 1

    data = json.loads(gzip.decompress(asset_path.read_bytes()).decode("utf-8"))
    pistes: list[list] = data.get("p", [])
    lifts: list[list] = data.get("l", [])

    needed_tiles: set[tuple[int, int]] = set()
    piste_coords: list[list[tuple[float, float]]] = []
    lift_coords: list[list[tuple[float, float]]] = []
    freeride_points_map: dict[int, list[tuple[float, float]]] = {}

    for p in pistes:
        pts = decode_delta_coords(p, 4)
        piste_coords.append(pts)
        if len(pts) >= 2:
            for pt in (pts[0], pts[-1]):
                tx, ty, _, _ = lat_lng_to_tile_px(pt[0], pt[1])
                needed_tiles.add((tx, ty))
            if p[1] == FREERIDE_DIFF_CODE:
                fr_pts = sample_freeride_coords(pts)
                freeride_points_map[p[0]] = fr_pts
                for pt in fr_pts:
                    tx, ty, _, _ = lat_lng_to_tile_px(pt[0], pt[1])
                    needed_tiles.add((tx, ty))

    for l in lifts:
        pts = decode_delta_coords(l, 3)
        lift_coords.append(pts)
        if len(pts) >= 2:
            for pt in (pts[0], pts[-1]):
                tx, ty, _, _ = lat_lng_to_tile_px(pt[0], pt[1])
                needed_tiles.add((tx, ty))

    print(f"Tuiles Terrarium z={ZOOM} uniques à charger : {len(needed_tiles)}")
    tile_grids: dict[tuple[int, int], list[float]] = {}
    with concurrent.futures.ThreadPoolExecutor(max_workers=12) as pool:
        for tile, grid in pool.map(fetch_tile, sorted(needed_tiles)):
            if grid is not None:
                tile_grids[tile] = grid

    print(f"Tuiles décodées avec succès : {len(tile_grids)}/{len(needed_tiles)}")

    def elev_at(lat: float, lng: float) -> int:
        tx, ty, px, py = lat_lng_to_tile_px(lat, lng)
        grid = tile_grids.get((tx, ty))
        if grid is None:
            return NO_ELEV
        v = grid[py * TILE_SIZE + px]
        return round(v) if (-500.0 <= v <= 9000.0) else NO_ELEV

    piste_elevs: list[int] = []
    for pts in piste_coords:
        if len(pts) >= 4 and pts[0] == pts[-1]:
            step = max(1, len(pts) // 8)
            elevs = [elev_at(pts[i][0], pts[i][1]) for i in range(0, len(pts), step)]
            valid = [e for e in elevs if e != NO_ELEV]
            if valid:
                piste_elevs.append(max(valid))
                piste_elevs.append(min(valid))
            else:
                piste_elevs.extend((NO_ELEV, NO_ELEV))
        elif len(pts) >= 2:
            piste_elevs.append(elev_at(pts[0][0], pts[0][1]))
            piste_elevs.append(elev_at(pts[-1][0], pts[-1][1]))
        else:
            piste_elevs.extend((NO_ELEV, NO_ELEV))

    lift_elevs: list[int] = []
    for pts in lift_coords:
        if len(pts) >= 2:
            lift_elevs.append(elev_at(pts[0][0], pts[0][1]))
            lift_elevs.append(elev_at(pts[-1][0], pts[-1][1]))
        else:
            lift_elevs.extend((NO_ELEV, NO_ELEV))

    freeride_samples: dict[str, list[int]] = {}
    for pid, fr_pts in freeride_points_map.items():
        packed: list[int] = []
        for lat, lng in fr_pts:
            tx, ty, px, py = lat_lng_to_tile_px(lat, lng)
            grid = tile_grids.get((tx, ty))
            if grid is None:
                continue
            sample = sample_terrain(grid, px, py, meters_per_pixel(ZOOM, ty))
            if sample is None:
                continue
            packed.append(round(sample[0]))
            packed.append(round(sample[1]))
            packed.append(round(sample[2]) % 360)
        if packed:
            freeride_samples[str(pid)] = packed

    payload = {
        "v": 2,
        "p": pistes,
        "l": lifts,
        "pe": piste_elevs,
        "le": lift_elevs,
        "fr": freeride_samples,
    }
    raw_bytes = json.dumps(payload, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    gz_bytes = gzip.compress(raw_bytes, compresslevel=9)
    asset_path.write_bytes(gz_bytes)

    print(
        f"Enrichi {asset_path.relative_to(root)} (v2) : "
        f"{len(pistes)} pistes, {len(lifts)} remontées, {len(freeride_samples)} freeride | "
        f"gzip {len(gz_bytes) / 1024:.0f} Ko"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
