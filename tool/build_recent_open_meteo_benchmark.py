#!/usr/bin/env python3
"""Construit le jeu de données de benchmark récent (hiver 2025-2026) couplant :
  - Forçage horaire réel Open-Meteo Historical Forecast (avec cloud_cover_low/mid/high
    et niveaux d'altitude 850/700/800 hPa, identique à la production CIME).
  - Observations terrain réelles Météo-France Open Data (Licence Ouverte Etalab 2.0) :
    hauteur de neige (NEIGETOT), T° de surface neige (TSNEIGE), T° air (T), vent (FF)
    et état de surface (ESNEIGE).

Permet un benchmark A/B rigoureux (Ancien Open-Meteo vs Nouveau Open-Meteo + Nivôses).
"""

from __future__ import annotations

import csv
import datetime as dt
import gzip
import io
import json
import os
from typing import Any

import requests

OUT_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "test",
    "fixtures",
    "snow_benchmark",
)

MF_URLS = {
    "38": "https://meteofrance.s3.sbg.io.cloud.ovh.net/data/synchro_ftp/BASE/HOR/H_38_latest-2025-2026.csv.gz",
    "73": "https://meteofrance.s3.sbg.io.cloud.ovh.net/data/synchro_ftp/BASE/HOR/H_73_latest-2025-2026.csv.gz",
}

STATIONS = [
    {"id": "om2025_alpe_huez_1860", "dept": "38", "poste": "38191400", "name": "L'Alpe d'Huez (1860 m, Grandes-Rousses)"},
    {"id": "om2025_deux_alpes_2550", "dept": "38", "poste": "38253400", "name": "Les 2 Alpes Toura (2550 m, Oisans)"},
    {"id": "om2025_la_rosiere_1867", "dept": "73", "poste": "73176400", "name": "La Rosière (1867 m, Haute-Tarentaise)"},
    {"id": "om2025_val_thorens_2283", "dept": "73", "poste": "73257405", "name": "Val Thorens (2283 m, Vanoise)"},
]

OM_FIELDS = (
    "temperature_2m,relative_humidity_2m,freezing_level_height,"
    "precipitation,rain,snowfall,snow_depth,"
    "direct_radiation,diffuse_radiation,wind_speed_10m,wind_direction_10m,"
    "cloud_cover,cloud_cover_low,cloud_cover_mid,cloud_cover_high,"
    "temperature_850hPa,temperature_700hPa,wind_speed_800hPa,wind_direction_800hPa"
)


def parse_mf_dept(dept: str, wanted_postes: set[str]) -> dict[str, dict[str, Any]]:
    print(f"Downloading Météo-France dept {dept} (2025-2026)...")
    r = requests.get(MF_URLS[dept], timeout=90)
    r.raise_for_status()
    out: dict[str, dict[str, Any]] = {}
    with gzip.GzipFile(fileobj=io.BytesIO(r.content)) as gz:
        reader = csv.DictReader(
            io.TextIOWrapper(gz, encoding="utf-8", errors="ignore"),
            delimiter=";",
        )
        for row in reader:
            poste = row.get("NUM_POSTE", "").strip()
            if poste not in wanted_postes:
                continue
            dt_str = row.get("AAAAMMJJHH", "").strip()
            if not ("2025110100" <= dt_str <= "2026043023"):
                continue
            neige_raw = row.get("NEIGETOT", "").strip()
            if not neige_raw:
                continue
            try:
                hs_cm = float(neige_raw)
            except ValueError:
                continue
            # Météo-France NEIGETOT est en cm (parfois mm si > 600, vérifions)
            t_utc = dt.datetime.strptime(dt_str, "%Y%m%d%H").replace(tzinfo=dt.timezone.utc)
            st = out.setdefault(
                poste,
                {
                    "lat": float(row["LAT"]),
                    "lng": float(row["LON"]),
                    "elev": float(row["ALTI"]),
                    "obs": [],
                },
            )
            obs_entry: dict[str, Any] = {
                "t": int(t_utc.timestamp()),
                "hs": round(hs_cm, 1),
            }
            for col, key in (("TSNEIGE", "tsurf"), ("T", "tair"), ("FF", "wind")):
                v = row.get(col, "").strip()
                if v:
                    try:
                        val = float(v)
                        if key == "wind":
                            val = round(val * 3.6, 1)
                        else:
                            val = round(val, 2)
                        obs_entry[key] = val
                    except ValueError:
                        pass
            es = row.get("ESNEIGE", "").strip()
            if es:
                obs_entry["esneige"] = es
            st["obs"].append(obs_entry)
    return out


def fetch_open_meteo_season(lat: float, lng: float) -> tuple[float, list[list[Any]]]:
    # Découpe en tranches de 2 mois pour des réponses rapides Open-Meteo
    chunks = [
        ("2025-10-15", "2025-12-31"),
        ("2026-01-01", "2026-02-28"),
        ("2026-03-01", "2026-04-20"),
    ]
    model_elev = 1500.0
    rows: list[list[Any]] = []
    for d0, d1 in chunks:
        r = None
        for attempt in range(2):
            try:
                r = requests.get(
                    "https://historical-forecast-api.open-meteo.com/v1/forecast",
                    params={
                        "latitude": f"{lat:.4f}",
                        "longitude": f"{lng:.4f}",
                        "start_date": d0,
                        "end_date": d1,
                        "hourly": OM_FIELDS,
                        "timezone": "GMT",
                    },
                    timeout=60,
                )
                r.raise_for_status()
                break
            except Exception:
                if attempt == 1:
                    raise
        assert r is not None
        d = r.json()
        model_elev = float(d.get("elevation", model_elev))
        h = d["hourly"]
        times = h["time"]

        def arr(k: str) -> list[Any]:
            return h.get(k, [])

        t2m = arr("temperature_2m")
        rh = arr("relative_humidity_2m")
        fl = arr("freezing_level_height")
        pr = arr("precipitation")
        dir_sw = arr("direct_radiation")
        dif_sw = arr("diffuse_radiation")
        ws = arr("wind_speed_10m")
        wd = arr("wind_direction_10m")
        cl = arr("cloud_cover")
        cl_l = arr("cloud_cover_low")
        cl_m = arr("cloud_cover_mid")
        cl_h = arr("cloud_cover_high")
        t850 = arr("temperature_850hPa")
        t700 = arr("temperature_700hPa")
        w800 = arr("wind_speed_800hPa")
        wd800 = arr("wind_direction_800hPa")
        sd = arr("snow_depth")

        for i, ts_str in enumerate(times):
            t_utc = dt.datetime.strptime(ts_str, "%Y-%m-%dT%H:%M").replace(tzinfo=dt.timezone.utc)
            ts = int(t_utc.timestamp())
            rows.append([
                ts,
                _r(t2m, i, 0.0, 2),
                _r(rh, i, 75.0, 1),
                _r(pr, i, 0.0, 2),
                _r(dir_sw, i, 0.0, 1),
                _r(dif_sw, i, 0.0, 1),
                _r(ws, i, 0.0, 1),
                _r(wd, i, 270.0, 1),
                _r(cl, i, 50.0, 1),
                _r(fl, i, model_elev, 0),
                _opt(cl_l, i, 1),
                _opt(cl_m, i, 1),
                _opt(cl_h, i, 1),
                _opt(t850, i, 2),
                _opt(t700, i, 2),
                _opt(w800, i, 1),
                _opt(wd800, i, 1),
                _opt_cm(sd, i),
            ])
    return model_elev, rows


def _r(arr: list[Any], i: int, fb: float, nd: int) -> float:
    if i < len(arr) and arr[i] is not None:
        return round(float(arr[i]), nd)
    return fb


def _opt(arr: list[Any], i: int, nd: int) -> float | None:
    if i < len(arr) and arr[i] is not None:
        return round(float(arr[i]), nd)
    return None


def _opt_cm(arr: list[Any], i: int) -> float | None:
    if i < len(arr) and arr[i] is not None:
        return round(float(arr[i]) * 100.0, 1)
    return None


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    by_dept: dict[str, set[str]] = {}
    for st in STATIONS:
        by_dept.setdefault(st["dept"], set()).add(st["poste"])

    mf_data: dict[str, dict[str, Any]] = {}
    for dept, postes in by_dept.items():
        mf_data.update(parse_mf_dept(dept, postes))

    for st in STATIONS:
        path = os.path.join(OUT_DIR, f"{st['id']}.json.gz")
        if os.path.exists(path):
            print(f"Skipping existing {os.path.relpath(path)}")
            continue
        poste = st["poste"]
        if poste not in mf_data:
            print(f"SKIP {st['id']} (no MF data)")
            continue
        info = mf_data[poste]
        print(f"Fetching Open-Meteo 2025-2026 for {st['name']} ({info['lat']:.3f}, {info['lng']:.3f})...")
        model_elev, hours = fetch_open_meteo_season(info["lat"], info["lng"])
        obs = sorted(info["obs"], key=lambda x: x["t"])
        payload = {
            "id": st["id"],
            "siteName": st["name"],
            "source": "Open-Meteo Historical Forecast + Météo-France Open Data (Etalab 2.0) 2025-2026",
            "lat": info["lat"],
            "lng": info["lng"],
            "elevationM": info["elev"],
            "modelElevationM": model_elev,
            "season": "2025-2026",
            "hours": hours,
            "obs": obs,
        }
        raw = json.dumps(payload, separators=(",", ":")).encode("utf-8")
        with gzip.open(path, "wb", compresslevel=9) as f:
            f.write(raw)
        n_ts = sum(1 for x in obs if "tsurf" in x)
        n_es = sum(1 for x in obs if "esneige" in x)
        print(
            f"  Wrote {os.path.relpath(path)}: {len(hours)}h (modelElev={model_elev:.0f}m, siteElev={info['elev']:.0f}m), "
            f"{len(obs)} obs (tsurf={n_ts}, esneige={n_es}), {os.path.getsize(path)/1024:.1f} KB gz"
        )


if __name__ == "__main__":
    main()
