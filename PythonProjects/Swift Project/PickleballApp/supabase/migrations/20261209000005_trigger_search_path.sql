-- The facilities trigger used PostGIS (geometry, st_y, st_geohash) without pinning search_path, so it failed
-- in sessions with a different search_path — e.g. pg_restore, which runs with search_path = ''.
-- Pin it like every other function. Found by the backup/restore round-trip test.
alter function private.facilities_before_write() set search_path = public, extensions, pg_temp;
