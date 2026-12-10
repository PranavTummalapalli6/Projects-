"""GeoJSON-seq from `osmium export` -> Overpass-style elements ({type,id,center,tags}) for pickleball features."""
import json, sys

def centroid(geom):
    t, c = geom["type"], geom["coordinates"]
    if t == "Point":
        return c[1], c[0]
    rings = {"LineString": [c], "Polygon": [c[0]], "MultiPolygon": [p[0] for p in c], "MultiLineString": c}.get(t)
    pts = [p for ring in (rings or []) for p in ring]
    if not pts:
        return None
    return sum(p[1] for p in pts) / len(pts), sum(p[0] for p in pts) / len(pts)

out = []
with open(sys.argv[1]) as f:
    for line in f:
        line = line.strip().lstrip("\x1e")
        if not line:
            continue
        feat = json.loads(line)
        tags = feat.get("properties") or {}
        if "pickleball" not in str(tags.get("sport", "")).lower():
            continue
        c = centroid(feat["geometry"])
        if not c:
            continue
        # osmium's --add-unique-id=type_id writes "n123" / "w123" / "r123" (some versions "w/123").
        # Areas ("a…") come from closed ways (id*2) or multipolygon relations (id*2+1); decode to the real OSM id
        # so external ids match those created by Overpass-based imports.
        raw = str(feat.get("id", "")).replace("/", "")
        if not raw[1:].isdigit() or raw[:1] not in "nwra":
            raise SystemExit(f"unexpected OSM id format: {feat.get('id')!r}")
        num = int(raw[1:])
        if raw[0] == "a":
            kind, num = ("way", num // 2) if num % 2 == 0 else ("relation", (num - 1) // 2)
        else:
            kind = {"n": "node", "w": "way", "r": "relation"}[raw[0]]
        out.append({"type": kind, "id": num, "center": {"lat": c[0], "lon": c[1]}, "tags": tags})
# osmium can export one closed way both as a line ("w…") and as an area ("a…"); keep one per OSM object.
unique = {}
for e in out:
    unique.setdefault((e["type"], e["id"]), e)
out = list(unique.values())
print(f"   pickleball features: {len(out)}")
json.dump(out, open(sys.argv[2], "w"))
