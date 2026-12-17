"""P5.14 - Data of other add-ons, read offline from copies of their SavedVariables.

Optional by design: a missing add-on or an unreadable file is reported, never an error. Adapters:
- Auctionator: AUCTIONATOR_VENDOR_PRICE_CACHE (itemID -> vendor price in copper) and
  AUCTIONATOR_POSTING_HISTORY (plain tables). AUCTIONATOR_PRICE_DATABASE is LibSerialize-encoded
  per realm ('serialized'=true) and is read at runtime through Auctionator.API.v1 instead.
- GatherMate2: gathering nodes per map (herbs, ore, fish, gas, treasure, archaeology, timber).
- TomTom: waypoints per profile and map with title, description and source add-on.
Further adapters are one entry in ADAPTERS. The output is private and never published.
"""
import argparse
import json
from pathlib import Path
from backup_paths import backup_folder, game_folder
import shutil
import tempfile

from savedvariables import Reader, bounded


def auctionator(roots):
    vendor = roots.get("AUCTIONATOR_VENDOR_PRICE_CACHE")
    history = roots.get("AUCTIONATOR_POSTING_HISTORY")
    prices = roots.get("AUCTIONATOR_PRICE_DATABASE")
    out = {"vendor_prices": {}, "posting_history": {}, "price_database": None}
    if isinstance(vendor, dict):
        out["vendor_prices"] = {str(k): v for k, v in vendor.items() if isinstance(v, (int, float))}
    if isinstance(history, dict):
        out["posting_history"] = {str(k): v for k, v in history.items() if k != "__dbversion"}
    if isinstance(prices, dict):
        realms = [k for k, v in prices.items() if isinstance(v, dict)]
        out["price_database"] = {"realms": len(realms), "serialized": any(prices[k].get("serialized") for k in realms),
                                 "note": "LibSerialize; runtime API price.external is used instead"}
    return out


GATHER_KINDS = ("Herb", "Mine", "Fish", "Gas", "Treasure", "Archaeology", "Timber")


def gathermate2(roots):
    """Node databases GatherMate2<Kind>DB[uiMapID][coord] = nodeID; coord = round(x*1e4)*1e6 + round(y*1e4)*100."""
    out = {}
    for kind in GATHER_KINDS:
        db = roots.get("GatherMate2" + kind + "DB")
        if not isinstance(db, dict):
            continue
        nodes = []
        for zone, entries in db.items():
            if not isinstance(entries, dict):
                continue
            for coord, node in entries.items():
                try:
                    c = int(coord)
                except (TypeError, ValueError):
                    continue
                nodes.append({"map": int(zone) if str(zone).isdigit() else zone, "x": (c // 1000000) / 10000,
                              "y": ((c % 1000000) // 100) / 10000, "node": node})
        out[kind.lower()] = nodes
    return out


def tomtom(roots):
    """TomTomWaypointsM.profiles[profile][uiMapID][key] = {mapID, x, y, title=, desc=, from=, ...}."""
    out = []
    profiles = (roots.get("TomTomWaypointsM") or {}).get("profiles")
    for profile, maps in (profiles or {}).items():
        for zone, points in (maps or {}).items() if isinstance(maps, dict) else ():
            for key, w in (points or {}).items() if isinstance(points, dict) else ():
                if not isinstance(w, dict):
                    continue
                out.append({"profile": profile, "map": w.get(1, zone), "x": w.get(2), "y": w.get(3),
                            "title": w.get("title"), "desc": w.get("desc"), "from": w.get("from"),
                            "persistent": w.get("persistent")})
    return {"waypoints": out}


ADAPTERS = {"Auctionator.lua": ("auctionator", auctionator), "GatherMate2.lua": ("gathermate2", gathermate2),
            "TomTom.lua": ("tomtom", tomtom)}


def load(path):
    """Roots of a SavedVariables file; undecodable bytes are replaced (binary strings stay unusable)."""
    return Reader(bounded(path).decode("utf-8-sig", errors="replace")).roots()


def collect(saved):
    """Adapter results for one SavedVariables directory; files are read from private copies."""
    result = {"rules": 1, "addons": {}, "unreadable": {}, "missing": []}
    with tempfile.TemporaryDirectory(prefix=".omniview-addons-") as tmp:
        for name, (key, adapter) in ADAPTERS.items():
            source = saved / name
            if not source.is_file():
                result["missing"].append(key)
                continue
            copy = Path(tmp) / name
            shutil.copyfile(source, copy)
            try:
                result["addons"][key] = adapter(load(copy))
            except Exception as error:  # an add-on's format is not ours: report, never fail
                result["unreadable"][key] = type(error).__name__ + ": " + str(error)[:160]
    return result


def main(saved, output):
    output.mkdir(parents=True, exist_ok=True)
    result = collect(saved)
    target = output / "addon-daten.json"
    target.write_text(json.dumps(result, ensure_ascii=False, indent=1), encoding="utf-8")
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--saved", type=Path, default=next(game_folder() / "WTF" / "Account".glob("*/SavedVariables"), Path(".")))
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    if args.output is None:
        args.output = backup_folder() / "Auswertungen"
    r = main(**vars(args))
    for key, data in r["addons"].items():
        print(key, {k: (len(v) if isinstance(v, (dict, list)) else "vorhanden" if v else v) for k, v in data.items()})
    print("fehlend", r["missing"], "unlesbar", list(r["unreadable"]))
