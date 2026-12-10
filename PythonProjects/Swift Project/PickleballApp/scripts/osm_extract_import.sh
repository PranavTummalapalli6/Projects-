#!/usr/bin/env bash
# Monthly court import from Geofabrik OpenStreetMap extracts (replaces live Overpass queries, which ban
# cloud servers such as Supabase's). For each region: download the .osm.pbf, keep features tagged with a
# pickleball sport, group adjacent courts with the app's own normalizer, and load them through the
# deduplicating public.import_facility() RPC.
#
#   SUPABASE_DB_URL=postgresql://... scripts/osm_extract_import.sh north-america/us/virginia north-america/us/maryland
#
# Needs: curl, osmium (osmium-tool), python3, deno, psql. Re-runs are safe: known courts are matched by
# their OSM id and only gaps are filled — community edits are never overwritten.
set -euo pipefail

: "${SUPABASE_DB_URL:?SUPABASE_DB_URL is required}"
[ $# -gt 0 ] || { echo "usage: osm_extract_import.sh <geofabrik-region> [...]" >&2; exit 1; }
here="$(cd "$(dirname "$0")" && pwd)"
app="$(cd "$here/.." && pwd)"
work="${WORK_DIR:-$(mktemp -d)}"
PSQL="${PSQL:-psql}"
DRY_RUN="${DRY_RUN:-0}"

for region in "$@"; do
  name="$(basename "$region")"
  echo "== $region"
  curl -fsSL --retry 3 -A "DinksyCourtImport/1.0 (monthly; github.com/PranavTummalapalli6)" \
    -o "$work/$name.osm.pbf" "https://download.geofabrik.de/$region-latest.osm.pbf"
  # Keep anything with a sport tag (plus the nodes its ways need), then export with geometry.
  osmium tags-filter --overwrite -o "$work/$name.sport.pbf" "$work/$name.osm.pbf" nwr/sport
  osmium export --overwrite -f geojsonseq --add-unique-id=type_id -o "$work/$name.geojsonseq" "$work/$name.sport.pbf"
  python3 -I "$here/osm_extract_elements.py" "$work/$name.geojsonseq" "$work/$name.elements.json"
  deno run --allow-read="$work,$app" --allow-write="$work" "$here/osm_normalize_run.ts" \
    "$work/$name.elements.json" "$work/$name.facilities.json"
  # Name unnamed courts after the park/school/community they sit in.
  osmium tags-filter --overwrite -o "$work/$name.places.pbf" "$work/$name.osm.pbf" \
    nwr/leisure=park,nature_reserve,recreation_ground,sports_centre,sports_hall \
    nwr/amenity=school,college,university,community_centre nwr/landuse=residential,recreation_ground nwr/club
  osmium export --overwrite -f geojsonseq -o "$work/$name.places.geojsonseq" "$work/$name.places.pbf"
  python3 -I "$here/osm_name_from_places.py" "$work/$name.facilities.json" "$work/$name.places.geojsonseq"
  python3 -I "$here/osm_import_sql.py" "$work/$name.facilities.json" "$work/$name.import.sql" "${TIME_ZONE:-America/New_York}"
  if [ "$DRY_RUN" = "1" ]; then
    echo "DRY_RUN: generated $work/$name.import.sql"
  else
    "$PSQL" "$SUPABASE_DB_URL" -v ON_ERROR_STOP=1 -q -At -f "$work/$name.import.sql" \
      | sort | uniq -c | awk '{print "   " $2 ": " $1}'
  fi
  rm -f "$work/$name.osm.pbf" "$work/$name.sport.pbf" "$work/$name.places.pbf" "$work/$name.places.geojsonseq"
done
