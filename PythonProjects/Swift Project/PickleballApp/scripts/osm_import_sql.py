"""Facilities JSON -> SQL calling public.import_facility() once per facility (source 'osm')."""
import json, sys
facilities, out_path, tz = json.load(open(sys.argv[1])), sys.argv[2], sys.argv[3]
def q(s):  # dollar-quote safely
    s = str(s); tag = "$x$"
    while tag in s: tag = tag[:-1] + "x$"
    return f"{tag}{s}{tag}"
with open(out_path, "w") as f:
    for c in facilities:
        attrs = {k: v for k, v in dict(c["attrs"], time_zone=tz).items() if v is not None}
        f.write(f"select public.import_facility('osm', {q(c['externalId'])}, {q(c['name'])}, "
                f"{float(c['lat'])}, {float(c['lng'])}, {q(json.dumps(attrs))}::jsonb);\n")
print(f"   SQL statements: {len(facilities)}")
