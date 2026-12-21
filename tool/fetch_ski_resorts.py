#!/usr/bin/env python3
"""Génère l'asset hors-ligne `assets/data/ski_resorts.json.gz` à partir d'OSM Overpass.

Usage (à relancer une fois par saison avant l'hiver) :
    python3 tool/fetch_ski_resorts.py

Format compact embarqué (précision 1e-6° ≈ 11 cm, delta-encodé) :
  {
    "v": 1,
    "p": [[id, diffCode, name, ref, lat0_e6, lon0_e6, dlat1, dlon1, ...], ...],
    "l": [[id, typeCode, name, lat0_e6, lon0_e6, dlat1, dlon1, ...], ...]
  }
"""

from __future__ import annotations

import gzip
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

ENDPOINTS = [
    "https://maps.mail.ru/osm/tools/overpass/api/interpreter",
    "https://overpass-api.de/api/interpreter",
]

# Zones France + domaines transfrontaliers (Suisse, Italie, Andorre, Espagne)
REGIONS: list[tuple[str, tuple[float, float, float, float]]] = [
    ("Alpes Nord", (45.2, 5.5, 46.5, 7.3)),
    ("Alpes Sud", (44.0, 5.7, 45.2, 7.7)),
    ("Pyrénées", (42.2, -1.0, 43.1, 2.5)),
    ("Jura & Vosges", (46.2, 5.5, 48.5, 7.4)),
    ("Massif Central", (44.4, 2.5, 45.8, 4.4)),
]

DIFF_MAP = {
    "novice": 0,
    "easy": 1,
    "intermediate": 2,
    "advanced": 3,
    "expert": 3,
    "freeride": 4,
}

LIFT_MAP = {
    "cable_car": 0,
    "gondola": 1,
    "mixed_lift": 1,
    "chair_lift": 2,
    "drag_lift": 3,
    "t-bar": 3,
    "j-bar": 3,
    "platter": 3,
}

PRECISION = 1_000_000  # 6 décimales ≈ 11 cm


def fetch_region(name: str, bbox: tuple[float, float, float, float]) -> list[dict]:
    s, w, n, e = bbox
    query = (
        f"[out:json][timeout:60];("
        f'way["piste:type"="downhill"]({s},{w},{n},{e});'
        f'way["aerialway"~"cable_car|gondola|mixed_lift|chair_lift|drag_lift|t-bar|platter"]({s},{w},{n},{e});'
        f");out tags geom;"
    )
    encoded = urllib.parse.urlencode({"data": query})

    for attempt in range(1, 4):
        for endpoint in ENDPOINTS:
            url = f"{endpoint}?{encoded}"
            req = urllib.request.Request(
                url,
                headers={
                    "User-Agent": "dev.cime.app/0.1.0 (annual-dataset-builder)",
                    "Accept": "application/json",
                },
            )
            try:
                with urllib.request.urlopen(req, timeout=75) as resp:
                    body = resp.read().decode("utf-8", errors="replace")
                    if resp.status == 200 and body.lstrip().startswith("{"):
                        data = json.loads(body)
                        elements = data.get("elements", [])
                        print(f"  [OK] {name}: {len(elements)} éléments ({endpoint})")
                        return elements
                    print(f"  [WARN] {name} HTTP {resp.status} sur {endpoint}")
            except Exception as err:
                print(f"  [WARN] {name} échec sur {endpoint} (essai {attempt}): {err}")
            time.sleep(2.0)
        time.sleep(4.0 * attempt)

    raise RuntimeError(f"Impossible de récupérer la région {name}")


def encode_coords(geom: list[dict]) -> list[int]:
    out: list[int] = []
    prev_lat = 0
    prev_lon = 0
    for idx, pt in enumerate(geom):
        lat = pt.get("lat")
        lon = pt.get("lon")
        if lat is None or lon is None:
            continue
        lat_i = round(float(lat) * PRECISION)
        lon_i = round(float(lon) * PRECISION)
        if idx == 0:
            out.append(lat_i)
            out.append(lon_i)
        else:
            dlat = lat_i - prev_lat
            dlon = lon_i - prev_lon
            if dlat == 0 and dlon == 0:
                continue
            out.append(dlat)
            out.append(dlon)
        prev_lat = lat_i
        prev_lon = lon_i
    return out


def main() -> int:
    root = Path(__file__).resolve().parent.parent
    out_path = root / "assets" / "data" / "ski_resorts.json.gz"
    out_path.parent.mkdir(parents=True, exist_ok=True)

    pistes_by_id: dict[int, list] = {}
    lifts_by_id: dict[int, list] = {}

    for i, (name, bbox) in enumerate(REGIONS):
        if i > 0:
            time.sleep(2.5)
        elements = fetch_region(name, bbox)
        for item in elements:
            if item.get("type") != "way":
                continue
            way_id = item.get("id")
            geom = item.get("geometry")
            if not isinstance(way_id, int) or not isinstance(geom, list):
                continue
            coords = encode_coords(geom)
            if len(coords) < 4:
                continue
            tags = item.get("tags") or {}
            way_name = (tags.get("name") or "").strip()
            aerialway = tags.get("aerialway")

            if aerialway:
                if way_id not in lifts_by_id:
                    type_code = LIFT_MAP.get(aerialway, 4)
                    lifts_by_id[way_id] = [way_id, type_code, way_name, *coords]
            elif tags.get("piste:type") == "downhill":
                if way_id not in pistes_by_id:
                    diff_code = DIFF_MAP.get(tags.get("piste:difficulty"), 5)
                    ref = (tags.get("piste:ref") or "").strip()
                    pistes_by_id[way_id] = [way_id, diff_code, way_name, ref, *coords]

    payload = {
        "v": 1,
        "p": list(pistes_by_id.values()),
        "l": list(lifts_by_id.values()),
    }
    raw_bytes = json.dumps(payload, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    gz_bytes = gzip.compress(raw_bytes, compresslevel=9)
    out_path.write_bytes(gz_bytes)

    print(
        f"\nGénéré {out_path.relative_to(root)} : "
        f"{len(pistes_by_id)} pistes, {len(lifts_by_id)} remontées | "
        f"brut {len(raw_bytes) / 1024:.0f} Ko -> gzip {len(gz_bytes) / 1024:.0f} Ko"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
