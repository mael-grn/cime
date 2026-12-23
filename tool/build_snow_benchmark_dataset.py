#!/usr/bin/env python3
"""Construit les fixtures scientifiques de benchmark pour SnowAlgorithm V4
à partir des jeux de données ouverts de référence :
  1. Col de Porte (1325 m, Chartreuse, France) — Morin et al. (2012), CC-BY-3.0
     DOI: 10.1594/PANGAEA.774246
  2. Weissfluhjoch (2540 m, Davos, Suisse) — SLF / Wever et al., ODbL 1.0
     DOI: 10.16904/1 (météo/neige) & DOI: 10.16904/2 (profils manuels ICSSG)

Produit des fichiers compacts `.json.gz` dans `test/fixtures/snow_benchmark/`.
"""

from __future__ import annotations

import argparse
import csv
import datetime as dt
import gzip
import io
import json
import math
import os
import xml.etree.ElementTree as ET
import zipfile
from typing import Any

import requests

DEFAULT_RAW_DIR = os.path.expanduser(
    "~/.gemini/antigravity/brain/89ee1497-5aee-4911-ba84-697fe00b3716/scratch/raw_data"
)
OUT_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "test",
    "fixtures",
    "snow_benchmark",
)

CDP_SEASONS = [(2005, 2006), (2007, 2008), (2009, 2010)]
WFJ_SEASONS = [(2007, 2008), (2009, 2010), (2011, 2012)]

URLS = {
    "wfj_v7.smet": "https://www.envidat.ch/dataset/38112bee-f865-4b29-ba19-47a99ba78833/resource/3074d1dc-6083-4025-9ac4-484cfa88658b/download/wfj_optimaldataset_v7.smet",
    "wfj_profiles.zip": "https://www.envidat.ch/dataset/0b294122-015c-46bf-b5c5-cc6d0a6f67c1/resource/f64d8a9f-36ea-40f6-9874-bc9071050d0a/download/wfjsnowprofiles19992014.zip",
    "CDP_ascii.zip": "https://hdl.handle.net/10013/epic.38613.d011",
    "CDP_profiles.zip": "https://hdl.handle.net/10013/epic.38613.d010",
}

WFJ_GRAIN_MAP = {
    0: "PPgp",
    1: "PP",
    2: "DF",
    3: "RG",
    4: "FC",
    5: "DH",
    6: "SH",
    7: "MF",
    8: "IF",
    9: "FCxr",
}

CAAML_HARDNESS_MAP = {
    "F": 1,
    "F-4F": 1,
    "4F": 2,
    "4F-1F": 2,
    "1F": 3,
    "1F-P": 3,
    "P": 4,
    "P-K": 4,
    "K": 5,
    "K-I": 5,
    "I": 6,
}

CAAML_LWC_MAP = {
    "D": 1,
    "M": 2,
    "W": 3,
    "V": 4,
    "S": 5,
}


def ensure_file(raw_dir: str, filename: str) -> str:
    os.makedirs(raw_dir, exist_ok=True)
    path = os.path.join(raw_dir, filename)
    if not os.path.exists(path):
        url = URLS[filename]
        print(f"Downloading {filename} from {url} ...")
        r = requests.get(url, timeout=90, stream=True)
        r.raise_for_status()
        with open(path, "wb") as f:
            for chunk in r.iter_content(1 << 16):
                f.write(chunk)
    return path


def rh_from_q_t_p(q_kg_kg: float, t_k: float, p_pa: float) -> float:
    """Convertit humidité spécifique (kg/kg), T (K) et P (Pa) en HR (%)."""
    t_c = t_k - 273.15
    es_pa = 610.94 * math.exp((17.625 * t_c) / (t_c + 243.04))
    e_pa = (q_kg_kg * p_pa) / (0.622 + 0.378 * q_kg_kg)
    return max(5.0, min(100.0, 100.0 * e_pa / max(es_pa, 1.0)))


def cloud_cover_from_lw(lw_down: float, t_k: float, rh_pct: float) -> float:
    """Estime la nébulosité (0..100 %) à partir du rayonnement IR descendant (Konzelmann 1994)."""
    sigma = 5.670374419e-8
    t_c = t_k - 273.15
    es_hpa = 6.1094 * math.exp((17.625 * t_c) / (t_c + 243.04))
    ea_hpa = es_hpa * (rh_pct / 100.0)
    eps_clear = min(0.92, 0.23 + 0.484 * ((ea_hpa / max(t_k, 200.0)) ** (1.0 / 8.0)))
    eps_obs = lw_down / (sigma * (t_k ** 4))
    if eps_obs <= eps_clear:
        return 0.0
    if eps_obs >= 0.96:
        return 100.0
    frac = math.sqrt((eps_obs - eps_clear) / max(0.04, 0.96 - eps_clear))
    return round(max(0.0, min(100.0, frac * 100.0)), 1)


def split_sw_erbs(sw_total: float, utc_time: dt.datetime, lat_deg: float, lng_deg: float) -> tuple[float, float]:
    """Décompose le rayonnement solaire global horizontal en direct + diffus (Erbs 1982)."""
    if sw_total <= 0.5:
        return 0.0, 0.0
    doy = utc_time.timetuple().tm_yday
    fhour = utc_time.hour + utc_time.minute / 60.0 - 0.5
    gamma = 2.0 * math.pi / 365.0 * (doy - 1 + (fhour - 12.0) / 24.0)
    eq_time = 229.18 * (
        0.000075
        + 0.001868 * math.cos(gamma)
        - 0.032077 * math.sin(gamma)
        - 0.014615 * math.cos(2 * gamma)
        - 0.040849 * math.sin(2 * gamma)
    )
    decl = (
        0.006918
        - 0.399912 * math.cos(gamma)
        + 0.070257 * math.sin(gamma)
        - 0.006758 * math.cos(2 * gamma)
        + 0.000907 * math.sin(2 * gamma)
    )
    tst = (fhour * 60.0 + eq_time + 4.0 * lng_deg) % 1440.0
    ha = math.radians(tst / 4.0 - 180.0)
    lat = math.radians(lat_deg)
    sin_el = max(0.0, math.sin(lat) * math.sin(decl) + math.cos(lat) * math.cos(decl) * math.cos(ha))
    if sin_el < 0.03:
        return 0.0, round(sw_total, 1)
    i0 = 1361.0 * (1.0 + 0.033 * math.cos(2.0 * math.pi * doy / 365.0)) * sin_el
    kt = max(0.0, min(1.0, sw_total / max(i0, 1.0)))
    if kt <= 0.22:
        kd = 1.0 - 0.09 * kt
    elif kt <= 0.80:
        kd = 0.9511 - 0.1604 * kt + 4.388 * (kt ** 2) - 16.638 * (kt ** 3) + 12.336 * (kt ** 4)
    else:
        kd = 0.165
    kd = max(0.12, min(1.0, kd))
    diffuse = sw_total * kd
    direct = max(0.0, sw_total - diffuse)
    return round(direct, 1), round(diffuse, 1)


def map_icssg_to_snow_quality(
    *,
    depth_cm: float,
    grain: str,
    mfcr: bool,
    wetness: int,
    hardness: int,
    density: float | None,
    tsurf_c: float | None,
) -> tuple[str, list[str]]:
    """Mappe une observation terrain ICSSG (Fierz et al. 2009) vers SnowQuality.
    Retourne `(primaryQuality, acceptedQualities)` pour évaluer à la fois
    la précision stricte et la compatibilité physique terrain.
    """
    if depth_cm < 5.0:
        return "bare", ["bare"]

    # Neige humide / gorgée d'eau (wetness 3..5 = wet / very wet / soaked)
    if wetness >= 3:
        if grain == "MF" and wetness == 3 and (hardness >= 3 or (tsurf_c is not None and tsurf_c < 0.0)):
            return "wet", ["wet", "springCorn"]
        return "wet", ["wet", "springCorn"]

    # Neige légèrement humide (wetness 2 = moist)
    if wetness == 2:
        if grain == "MF":
            return "springCorn", ["springCorn", "wet"]
        return "wet", ["wet", "springCorn", "crust"]

    # Croûte de regel / glace / grains fondus regelés secs
    if mfcr or grain == "IF" or grain == "MFcr":
        if hardness >= 4:
            return "hardFrozen", ["hardFrozen", "crust"]
        return "crust", ["crust", "hardFrozen"]

    if grain == "MF":
        # MF sec sans wetness explicite (ex. CAAML sans balise lwc) :
        # si Tsurf >= -0.3°C -> moquette/humide, sinon regelé (dure/croûte).
        if tsurf_c is not None and tsurf_c >= -0.3:
            if hardness >= 4:
                return "springCorn", ["springCorn", "hardFrozen", "crust", "wet"]
            return "wet", ["wet", "springCorn", "crust"]
        if hardness >= 4:
            return "hardFrozen", ["hardFrozen", "crust"]
        return "crust", ["crust", "hardFrozen", "springCorn"]

    # Poudre fraîche (PP / PPgp secs, tendres)
    if grain in ("PP", "PPgp"):
        if hardness <= 2 and (density is None or density < 185.0):
            return "powder", ["powder"]
        return "powder", ["powder", "settled", "windPacked"]

    # Neige en cours de décomposition (DF)
    if grain == "DF":
        if hardness >= 3:
            return "windPacked", ["windPacked", "settled"]
        if density is not None and density < 165.0 and hardness <= 1:
            return "powder", ["powder", "settled"]
        return "settled", ["settled", "powder"]

    # Grains fins arrondis (RG) : ventée si dure (hardness >= 3), sinon froide tassée
    if grain == "RG":
        if hardness >= 3:
            return "windPacked", ["windPacked", "settled", "crust"]
        return "settled", ["settled", "windPacked"]

    # Faces planes / gobelets (FC, FCxr, DH) : neige froide sèche
    if grain in ("FC", "FCxr", "DH"):
        return "settled", ["settled", "powder"]

    return "settled", ["settled"]


def build_cdp_fixtures(raw_dir: str) -> None:
    ascii_zip = ensure_file(raw_dir, "CDP_ascii.zip")
    prof_zip = ensure_file(raw_dir, "CDP_profiles.zip")

    # 1. Indexer les observations journalières et horaires
    daily_by_ts: dict[int, dict[str, Any]] = {}
    hor_obs: dict[int, dict[str, float]] = {}

    with zipfile.ZipFile(ascii_zip) as zf:
        with zf.open("CDP_ascii/CDP_daily_eval.dat") as f:
            reader = csv.reader(io.TextIOWrapper(f, encoding="utf-8", errors="ignore"))
            next(reader); next(reader)
            for row in reader:
                if len(row) < 7 or not row[0]:
                    continue
                t = dt.datetime.strptime(row[0], "%Y-%m-%d %H:%M:%S").replace(tzinfo=dt.timezone.utc)
                ts = int(t.timestamp())
                hs = _f(row[1]) or _f(row[2])
                swe = _f(row[5]) or _f(row[6])
                if hs is not None or swe is not None:
                    daily_by_ts[ts] = {"t": ts, "hs": _r(hs), "swe": _r(swe)}

        with zf.open("CDP_ascii/CDP_hor_eval.dat") as f:
            reader = csv.reader(io.TextIOWrapper(f, encoding="utf-8", errors="ignore"))
            next(reader); next(reader)
            for row in reader:
                if len(row) < 9 or not row[0]:
                    continue
                if row[0].endswith("12:00:00"):
                    t = dt.datetime.strptime(row[0], "%Y-%m-%d %H:%M:%S").replace(tzinfo=dt.timezone.utc)
                    ts = int(t.timestamp())
                    hs = _f(row[1])
                    alb = _f(row[7])
                    tsurf_k = _f(row[8])
                    tsurf_c = (tsurf_k - 273.15) if (tsurf_k is not None and 200.0 < tsurf_k < 310.0) else None
                    entry = daily_by_ts.setdefault(ts, {"t": ts})
                    if entry.get("hs") is None and hs is not None:
                        entry["hs"] = _r(hs)
                    if tsurf_c is not None:
                        entry["tsurf"] = round(tsurf_c, 2)
                    if alb is not None and 0.1 < alb < 0.99:
                        entry["alb"] = round(alb, 3)

    # 2. Parser tous les profils CAAML
    profiles_all: list[dict[str, Any]] = []
    with zipfile.ZipFile(prof_zip) as zf:
        for name in sorted(zf.namelist()):
            if not name.endswith(".caaml"):
                continue
            root = ET.fromstring(zf.read(name))
            time_el = next((el for el in root.iter() if el.tag.endswith("timePosition")), None)
            if time_el is None or not time_el.text:
                continue
            ts_str = time_el.text.strip()[:19]
            t = dt.datetime.strptime(ts_str, "%Y-%m-%d %H:%M:%S").replace(tzinfo=dt.timezone.utc)
            hs_el = next((el for el in root.iter() if el.tag.endswith("snowHeight")), None)
            depth_cm = _f(hs_el.text) if hs_el is not None and hs_el.text else None

            layers = []
            for el in root.iter():
                if el.tag.endswith("Layer"):
                    ld: dict[str, Any] = {}
                    for ch in el:
                        tag = ch.tag.split("}")[-1]
                        if tag in ("depthTop", "thickness", "density"):
                            ld[tag] = _f(ch.text)
                        elif tag in ("grainFormPrimary", "grainFormSecondary", "hardness", "lwc"):
                            ld[tag] = (ch.text or "").strip()
                    layers.append(ld)

            if not layers or depth_cm is None:
                continue
            layers.sort(key=lambda x: x.get("depthTop") or 0.0)
            # Ignorer une fine pellicule de givre de surface (SH <= 2 cm)
            top = layers[0]
            if top.get("grainFormPrimary") == "SH" and (top.get("thickness") or 0.0) <= 2.5 and len(layers) > 1:
                top = layers[1]

            # Température de surface (depth == 0.0)
            tsurf_c = None
            for obs in root.iter():
                if obs.tag.endswith("Obs"):
                    d_val = None
                    t_val = None
                    for ch in obs:
                        tag = ch.tag.split("}")[-1]
                        if tag == "depth":
                            d_val = _f(ch.text)
                        elif tag == "snowTemp":
                            t_val = _f(ch.text)
                    if d_val is not None and d_val <= 1.0 and t_val is not None:
                        tsurf_c = t_val
                        break

            grain = top.get("grainFormPrimary") or "RG"
            mfcr = (grain == "MFcr") or (top.get("grainFormSecondary") == "MFcr")
            hardness = CAAML_HARDNESS_MAP.get(top.get("hardness") or "", 2)
            wetness = CAAML_LWC_MAP.get(top.get("lwc") or "", 1)
            density = top.get("density")
            primary_q, accepted_q = map_icssg_to_snow_quality(
                depth_cm=depth_cm,
                grain=grain,
                mfcr=mfcr,
                wetness=wetness,
                hardness=hardness,
                density=density,
                tsurf_c=tsurf_c,
            )
            profiles_all.append({
                "t": int(t.timestamp()),
                "hs": round(depth_cm, 1),
                "grain": grain,
                "mfcr": mfcr,
                "wetness": wetness,
                "hardness": hardness,
                "density": _r(density),
                "tsurf": _r(tsurf_c),
                "primaryQuality": primary_q,
                "acceptedQualities": accepted_q,
            })

    # 3. Extraire chaque saison (1er oct -> 31 mai)
    season_windows = {
        (y1, y2): (
            int(dt.datetime(y1, 10, 1, 0, 0, tzinfo=dt.timezone.utc).timestamp()),
            int(dt.datetime(y2, 5, 31, 23, 0, tzinfo=dt.timezone.utc).timestamp()),
        )
        for y1, y2 in CDP_SEASONS
    }
    hours_by_season: dict[tuple[int, int], list[list[float]]] = {s: [] for s in CDP_SEASONS}

    with zipfile.ZipFile(ascii_zip) as zf:
        with zf.open("CDP_ascii/CDP_met_insitu.dat") as f:
            reader = csv.reader(io.TextIOWrapper(f, encoding="utf-8", errors="ignore"))
            next(reader); next(reader)
            for row in reader:
                if len(row) < 10 or not row[0]:
                    continue
                y = int(row[0][:4])
                if y < 2005 or y > 2010:
                    continue
                t = dt.datetime.strptime(row[0], "%Y-%m-%d %H:%M:%S").replace(tzinfo=dt.timezone.utc)
                ts = int(t.timestamp())
                target = None
                for s, (s0, s1) in season_windows.items():
                    if s0 <= ts <= s1:
                        target = s
                        break
                if target is None:
                    continue
                t_k = float(row[1])
                q = float(row[2])
                wind_ms = max(0.0, float(row[3]))
                rain_s = max(0.0, float(row[4]))
                snow_s = max(0.0, float(row[5]))
                lw_down = float(row[6])
                dir_sw = max(0.0, float(row[7]))
                sca_sw = max(0.0, float(row[8]))
                p_pa = float(row[9])
                temp_c = round(t_k - 273.15, 2)
                rh_pct = round(rh_from_q_t_p(q, t_k, p_pa), 1)
                precip_mm = round((rain_s + snow_s) * 3600.0, 2)
                cloud_pct = cloud_cover_from_lw(lw_down, t_k, rh_pct)
                hours_by_season[target].append([
                    ts,
                    temp_c,
                    rh_pct,
                    precip_mm,
                    round(dir_sw, 1),
                    round(sca_sw, 1),
                    round(wind_ms * 3.6, 1),
                    270.0,
                    cloud_pct,
                ])

    for s in CDP_SEASONS:
        s0, s1 = season_windows[s]
        daily = sorted(
            [v for ts, v in daily_by_ts.items() if s0 <= ts <= s1 and v.get("hs") is not None],
            key=lambda x: x["t"],
        )
        profs = [p for p in profiles_all if s0 <= p["t"] <= s1]
        payload = {
            "id": f"cdp_{s[0]}_{s[1]}",
            "siteName": "Col de Porte (Chartreuse, FR)",
            "source": "Morin et al. (2012) ESSD — PANGAEA 10.1594/PANGAEA.774246 (CC-BY-3.0)",
            "lat": 45.30,
            "lng": 5.77,
            "elevationM": 1325.0,
            "slopeDeg": 0.0,
            "aspectDeg": 0.0,
            "season": f"{s[0]}-{s[1]}",
            "hours": hours_by_season[s],
            "dailyObs": daily,
            "profiles": profs,
        }
        write_fixture(payload)


def build_wfj_fixtures(raw_dir: str) -> None:
    smet_path = ensure_file(raw_dir, "wfj_v7.smet")
    prof_zip = ensure_file(raw_dir, "wfj_profiles.zip")

    # 1. Parser les profils bi-mensuels WFJ
    profiles_all: list[dict[str, Any]] = []
    with zipfile.ZipFile(prof_zip) as zf:
        names = set(zf.namelist())
        for n in sorted(names):
            if not n.endswith(".SNOWGRAIN.dat"):
                continue
            base = n.split("/")[-1]
            y, m, d = int(base[1:5]), int(base[5:7]), int(base[7:9])
            # Profils manuels WFJ réalisés vers 08:30–09:00 UTC (09:30–10:00 CET)
            t = dt.datetime(y, m, d, 9, 0, tzinfo=dt.timezone.utc)
            lines = [
                l.split()
                for l in zf.read(n).decode("utf-8", errors="ignore").splitlines()
                if l.strip()
            ]
            rows = [r for r in lines if len(r) >= 11]
            if not rows:
                continue
            rows.sort(key=lambda r: float(r[1]), reverse=True)
            depth_cm = float(rows[0][1])
            top = rows[0]
            # Ignorer une fine pellicule SH <= 2.5 cm si couche en dessous
            if int(top[10]) == 6 and (float(top[1]) - float(top[0])) <= 2.5 and len(rows) > 1:
                top = rows[1]

            grain_code = int(top[10])
            grain = WFJ_GRAIN_MAP.get(grain_code, "RG")
            mfcr = int(top[9]) == 1
            wetness = max(int(top[3]), int(top[4]))
            hardness = round((int(top[5]) + int(top[6])) / 2.0)

            # Densité de la couche de surface depuis WATER_EQUIV.dat
            density = None
            we_name = n.replace(".SNOWGRAIN.dat", ".WATER_EQUIV.dat")
            if we_name in names:
                we_rows = [
                    l.split()
                    for l in zf.read(we_name).decode("utf-8", errors="ignore").splitlines()
                    if len(l.split()) >= 5
                ]
                if we_rows:
                    we_rows.sort(key=lambda r: float(r[1]), reverse=True)
                    density = _f(we_rows[0][4])

            # Température de surface depuis TEMP.dat
            tsurf_c = None
            t_name = n.replace(".SNOWGRAIN.dat", ".TEMP.dat")
            if t_name in names:
                t_rows = [
                    l.split()
                    for l in zf.read(t_name).decode("utf-8", errors="ignore").splitlines()
                    if len(l.split()) >= 2
                ]
                if t_rows:
                    t_rows.sort(key=lambda r: float(r[0]), reverse=True)
                    tsurf_c = _f(t_rows[0][1])

            primary_q, accepted_q = map_icssg_to_snow_quality(
                depth_cm=depth_cm,
                grain=grain,
                mfcr=mfcr,
                wetness=wetness,
                hardness=hardness,
                density=density,
                tsurf_c=tsurf_c,
            )
            profiles_all.append({
                "t": int(t.timestamp()),
                "hs": round(depth_cm, 1),
                "grain": grain,
                "mfcr": mfcr,
                "wetness": wetness,
                "hardness": hardness,
                "density": _r(density),
                "tsurf": _r(tsurf_c),
                "primaryQuality": primary_q,
                "acceptedQualities": accepted_q,
            })

    # 2. Agréger les données 30 min SMET en pas horaire UTC
    season_windows = {
        (y1, y2): (
            int(dt.datetime(y1, 10, 1, 0, 0, tzinfo=dt.timezone.utc).timestamp()),
            int(dt.datetime(y2, 6, 30, 23, 0, tzinfo=dt.timezone.utc).timestamp()),
        )
        for y1, y2 in WFJ_SEASONS
    }
    hourly_acc: dict[tuple[int, int], dict[int, dict[str, list[float]]]] = {
        s: {} for s in WFJ_SEASONS
    }
    daily_obs: dict[tuple[int, int], dict[int, dict[str, Any]]] = {
        s: {} for s in WFJ_SEASONS
    }

    in_data = False
    with open(smet_path, "r", encoding="utf-8", errors="ignore") as f:
        for line in f:
            if not in_data:
                if line.startswith("[DATA]"):
                    in_data = True
                continue
            parts = line.split()
            if len(parts) < 16:
                continue
            y = int(parts[0][:4])
            if y < 2007 or y > 2012:
                continue
            # timestamp en UTC+1 -> convertir en UTC
            t_local = dt.datetime.strptime(parts[0], "%Y-%m-%dT%H:%M")
            t_utc = (t_local - dt.timedelta(hours=1)).replace(tzinfo=dt.timezone.utc)
            # Arrondir au pas horaire supérieur (fin d'intervalle)
            hour_utc = t_utc.replace(minute=0, second=0)
            ts = int(hour_utc.timestamp())

            target = None
            for s, (s0, s1) in season_windows.items():
                if s0 <= ts <= s1:
                    target = s
                    break
            if target is None:
                continue

            ta = _smet(parts[1])
            rh = _smet(parts[2])
            vw = _smet(parts[3])
            dw = _smet(parts[4])
            iswr = _smet(parts[5])
            oswr = _smet(parts[6])
            ilwr = _smet(parts[7])
            psum = _smet(parts[9])
            hs_m = _smet(parts[10])
            hs = _smet(parts[11])
            tss = _smet(parts[13])
            swe_m = _smet(parts[15])

            bucket = hourly_acc[target].setdefault(
                ts,
                {"ta": [], "rh": [], "vw": [], "dw": [], "iswr": [], "ilwr": [], "psum": []},
            )
            if ta is not None: bucket["ta"].append(ta)
            if rh is not None: bucket["rh"].append(rh)
            if vw is not None: bucket["vw"].append(max(0.0, vw))
            if dw is not None: bucket["dw"].append(dw)
            if iswr is not None: bucket["iswr"].append(max(0.0, iswr))
            if ilwr is not None: bucket["ilwr"].append(ilwr)
            if psum is not None: bucket["psum"].append(max(0.0, psum))

            # Observation journalière à 11:00 UTC (12:00 CET)
            if t_local.hour == 12 and t_local.minute == 0:
                entry = daily_obs[target].setdefault(ts, {"t": ts})
                best_hs = hs_m if hs_m is not None else hs
                if best_hs is not None and best_hs >= 0.0:
                    entry["hs"] = round(best_hs, 1)
                if swe_m is not None and swe_m >= 0.0:
                    entry["swe"] = round(swe_m, 1)
                if tss is not None and 200.0 < tss < 310.0:
                    entry["tsurf"] = round(tss - 273.15, 2)
                if iswr is not None and oswr is not None and iswr > 40.0 and 0.0 <= oswr <= iswr:
                    entry["alb"] = round(oswr / iswr, 3)

    for s in WFJ_SEASONS:
        s0, s1 = season_windows[s]
        hours_out: list[list[float]] = []
        last_t_k = 270.0
        last_rh = 75.0
        for ts in sorted(hourly_acc[s].keys()):
            b = hourly_acc[s][ts]
            t_k = sum(b["ta"]) / len(b["ta"]) if b["ta"] else last_t_k
            last_t_k = t_k
            rh_pct = (sum(b["rh"]) / len(b["rh"])) * 100.0 if b["rh"] else last_rh
            rh_pct = max(5.0, min(100.0, rh_pct))
            last_rh = rh_pct
            vw = sum(b["vw"]) / len(b["vw"]) if b["vw"] else 0.0
            dw = b["dw"][0] if b["dw"] else 270.0
            iswr = sum(b["iswr"]) / len(b["iswr"]) if b["iswr"] else 0.0
            ilwr = sum(b["ilwr"]) / len(b["ilwr"]) if b["ilwr"] else None
            psum = sum(b["psum"]) if b["psum"] else 0.0
            t_utc = dt.datetime.fromtimestamp(ts, tz=dt.timezone.utc)
            dir_sw, dif_sw = split_sw_erbs(iswr, t_utc, 46.833, 9.806)
            cloud = cloud_cover_from_lw(ilwr, t_k, rh_pct) if ilwr is not None else (90.0 if psum > 0.1 else 40.0)
            hours_out.append([
                ts,
                round(t_k - 273.15, 2),
                round(rh_pct, 1),
                round(psum, 2),
                dir_sw,
                dif_sw,
                round(vw * 3.6, 1),
                round(dw, 1),
                cloud,
            ])

        daily = sorted(
            [v for v in daily_obs[s].values() if v.get("hs") is not None],
            key=lambda x: x["t"],
        )
        profs = [p for p in profiles_all if s0 <= p["t"] <= s1]
        payload = {
            "id": f"wfj_{s[0]}_{s[1]}",
            "siteName": "Weissfluhjoch (Davos, CH)",
            "source": "SLF / Wever et al. — EnviDat 10.16904/1 & 10.16904/2 (ODbL 1.0)",
            "lat": 46.833,
            "lng": 9.806,
            "elevationM": 2540.0,
            "slopeDeg": 0.0,
            "aspectDeg": 0.0,
            "season": f"{s[0]}-{s[1]}",
            "hours": hours_out,
            "dailyObs": daily,
            "profiles": profs,
        }
        write_fixture(payload)


def write_fixture(payload: dict[str, Any]) -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, f"{payload['id']}.json.gz")
    raw = json.dumps(payload, separators=(",", ":")).encode("utf-8")
    with gzip.open(path, "wb", compresslevel=9) as f:
        f.write(raw)
    print(
        f"Wrote {os.path.relpath(path)}: "
        f"{len(payload['hours'])}h, {len(payload['dailyObs'])} daily obs, "
        f"{len(payload['profiles'])} snowpits "
        f"({os.path.getsize(path) / 1024:.1f} KB gz)"
    )


def _f(val: str | None) -> float | None:
    if val is None:
        return None
    s = val.strip()
    if not s:
        return None
    try:
        v = float(s)
        return None if (math.isnan(v) or v <= -900.0) else v
    except ValueError:
        return None


def _smet(val: str) -> float | None:
    v = _f(val)
    return None if (v is None or abs(v + 999.0) < 0.01) else v


def _r(val: float | None) -> float | None:
    return None if val is None else round(val, 1)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--raw-dir", default=DEFAULT_RAW_DIR)
    args = parser.parse_args()
    build_cdp_fixtures(args.raw_dir)
    build_wfj_fixtures(args.raw_dir)


if __name__ == "__main__":
    main()
