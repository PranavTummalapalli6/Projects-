"""Names unnamed courts after the named place they sit in (park, school, community centre, residential community…).

    python3 -I osm_name_from_places.py facilities.json places.geojsonseq

Rewrites facilities.json in place. Picks the smallest containing place (a school inside a park gets the
school's name); if none contains the court, the nearest place boundary within NEAR_METERS. Residential
communities and schools also set an access hint, used only when access is otherwise unknown.
"""
import json, math, re, sys

GENERIC = "Pickleball courts"
# Names that only describe courts ("Tennis & Basketball Courts") say nothing about where the courts are.
GENERIC_RE = re.compile(r"^\s*((tennis|basketball|pickleball|sports?|courts?|multi[- ]?use|athletic|&|and|the|/|,)\s*)+$", re.I)

def is_generic(name):
    return not name or bool(GENERIC_RE.match(name))
NEAR_METERS = 100
CELL = 0.02  # ~2 km grid for the spatial index

def kind_of(tags):
    if tags.get("amenity") in ("school", "college", "university"): return "school"
    if tags.get("landuse") == "residential" or tags.get("place") in ("neighbourhood", "suburb"): return "residential"
    if tags.get("amenity") == "community_centre": return "community"
    if tags.get("leisure") in ("park", "nature_reserve", "recreation_ground") or tags.get("landuse") == "recreation_ground": return "park"
    if tags.get("leisure") in ("sports_centre", "sports_hall") or "club" in tags: return "sports"
    return None

def rings_of(geom):
    t, c = geom["type"], geom["coordinates"]
    if t == "Polygon": return [c]
    if t == "MultiPolygon": return c
    return []

def inside(lng, lat, poly):  # poly = [outer, hole1, ...]; ray casting
    def in_ring(ring):
        hit, j = False, len(ring) - 1
        for i in range(len(ring)):
            xi, yi = ring[i]; xj, yj = ring[j]
            if (yi > lat) != (yj > lat) and lng < (xj - xi) * (lat - yi) / ((yj - yi) or 1e-15) + xi:
                hit = not hit
            j = i
        return hit
    return in_ring(poly[0]) and not any(in_ring(h) for h in poly[1:])

def area(poly):
    r = poly[0]
    return abs(sum(r[i][0] * r[i - 1][1] - r[i - 1][0] * r[i][1] for i in range(len(r)))) / 2

def meters(lat1, lng1, lat2, lng2):
    return math.hypot(math.radians(lat2 - lat1), math.radians(lng2 - lng1) * math.cos(math.radians(lat1))) * 6371000

def meters_to_ring(lat, lng, ring):
    """Distance from a point to the nearest edge of a ring (local equirectangular projection)."""
    k = math.cos(math.radians(lat))
    px, py = lng * k, lat
    best = float("inf")
    for (x1, y1), (x2, y2) in zip(ring, ring[1:]):
        ax, ay, bx, by = x1 * k, y1, x2 * k, y2
        dx, dy = bx - ax, by - ay
        t = 0.0 if dx == dy == 0 else max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
        best = min(best, math.hypot(px - (ax + t * dx), py - (ay + t * dy)))
    return math.radians(best) * 6371000

def load_places(path):
    places, grid = [], {}
    with open(path) as f:
        for line in f:
            line = line.strip().lstrip("\x1e")
            if not line: continue
            feat = json.loads(line)
            tags = feat.get("properties") or {}
            name, kind = (tags.get("name") or "").strip(), kind_of(tags)
            polys = rings_of(feat["geometry"])
            if is_generic(name) or not kind or not polys: continue
            for poly in polys:
                xs = [p[0] for p in poly[0]]; ys = [p[1] for p in poly[0]]
                idx = len(places)
                places.append({"name": name, "kind": kind, "poly": poly, "area": area(poly),
                               "bbox": (min(xs), min(ys), max(xs), max(ys))})
                for gx in range(int(min(xs) // CELL), int(max(xs) // CELL) + 1):
                    for gy in range(int(min(ys) // CELL), int(max(ys) // CELL) + 1):
                        grid.setdefault((gx, gy), []).append(idx)
    return places, grid

def best_place(lat, lng, places, grid):
    cands = {i for dx in (-1, 0, 1) for dy in (-1, 0, 1) for i in grid.get((int(lng // CELL) + dx, int(lat // CELL) + dy), [])}
    containing = [places[i] for i in cands if places[i]["bbox"][0] <= lng <= places[i]["bbox"][2]
                  and places[i]["bbox"][1] <= lat <= places[i]["bbox"][3] and inside(lng, lat, places[i]["poly"])]
    # Residential polygons are large catch-alls: prefer any non-residential container first.
    specific = [p for p in containing if p["kind"] != "residential"]
    if specific: return min(specific, key=lambda p: p["area"])
    near = []
    for i in cands:
        p = places[i]
        if p["kind"] == "residential": continue
        d = meters_to_ring(lat, lng, p["poly"][0])
        if d <= NEAR_METERS: near.append((d, p))
    if near: return min(near, key=lambda t: t[0])[1]
    return min(containing, key=lambda p: p["area"]) if containing else None

def display_name(p):
    if p["kind"] == "residential":
        return f"{p['name']} community courts"
    return p["name"]

def main(fac_path, places_path):
    facilities = json.load(open(fac_path))
    places, grid = load_places(places_path)
    named = hints = 0
    for c in facilities:
        if not is_generic(c["name"]): continue
        c["name"] = GENERIC
        p = best_place(c["lat"], c["lng"], places, grid)
        if not p: continue
        c["name"] = display_name(p)[:160]; named += 1
        attrs = c.setdefault("attrs", {})
        if not attrs.get("access_type"):
            if p["kind"] == "residential": attrs["access_type"] = "hoa"; hints += 1
            elif p["kind"] == "school": attrs["access_type"] = "school_restricted"; hints += 1
    json.dump(facilities, open(fac_path, "w"))
    total = sum(1 for c in facilities if c["name"] == GENERIC) + named
    print(f"   named from places: {named} of {total} unnamed ({len(places)} named places loaded; {hints} access hints)")

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
