-- Re-imports may now (1) replace the generic name 'Pickleball courts' with a real one (e.g. the park the
-- courts sit in, derived by scripts/osm_name_from_places.py) and (2) fill access_type when it is still
-- 'unknown'. Names or access set by the community or official sources are never overwritten.
set search_path = public, extensions;

create or replace function private.fill_unknown_access(p_facility_id uuid, p_attrs jsonb) returns void
language sql set search_path = public, extensions, pg_temp as $$
  update public.facility_access
     set access_type = p_attrs ->> 'access_type', verification_status = 'partially_verified', confidence = 0.3
   where facility_id = p_facility_id and access_type = 'unknown'
     and p_attrs ? 'access_type' and p_attrs ->> 'access_type' <> 'unknown'
$$;
revoke execute on function private.fill_unknown_access(uuid, jsonb) from public, anon, authenticated;

create or replace function public.import_facility(
  p_source text, p_external_id text, p_name text, p_latitude double precision, p_longitude double precision,
  p_attrs jsonb default '{}'::jsonb
) returns text
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare
  v_pt geography;
  v_existing uuid;
  v_id uuid;
  v_courts int := nullif(p_attrs ->> 'courts', '')::int;
  v_pb int := nullif(p_attrs ->> 'pickleball_courts', '')::int;
begin
  if not private.valid_point(p_latitude, p_longitude) or coalesce(trim(p_name), '') = '' then
    raise exception 'invalid import row %', p_external_id using errcode = '22023';
  end if;
  v_pt := private.make_point(p_latitude, p_longitude);

  select facility_id into v_existing from public.facility_sources where source = p_source and external_id = p_external_id;
  if v_existing is not null then
    -- Re-import: refresh source-owned gaps only; never overwrite community-maintained values.
    update public.facilities set
      total_physical_courts = coalesce(total_physical_courts, v_courts),
      default_pickleball_courts = coalesce(default_pickleball_courts, v_pb),
      has_lights = coalesce(has_lights, (p_attrs ->> 'lit')::boolean),
      hours_rule = coalesce(hours_rule, p_attrs ->> 'hours_rule'),
      hours_note = coalesce(hours_note, left(p_attrs ->> 'hours_note', 300)),
      name = case when name = 'Pickleball courts' and trim(p_name) <> 'Pickleball courts' then left(trim(p_name), 160) else name end,
      source_last_updated = now()
    where id = v_existing;
    perform private.fill_unknown_access(v_existing, p_attrs);
    update public.facility_sources set raw = p_attrs, imported_at = now() where source = p_source and external_id = p_external_id;
    return 'updated';
  end if;

  select f.id into v_existing from public.facilities f
  where st_dwithin(f.location, v_pt, 250) and f.existence_status <> 'rejected'
    and (st_distance(f.location, v_pt) <= 60 or similarity(f.name_normalized, private.normalize_name(p_name)) >= 0.45)
  order by st_distance(f.location, v_pt) limit 1;

  if v_existing is not null then
    insert into public.facility_sources (facility_id, source, external_id, raw) values (v_existing, p_source, p_external_id, p_attrs);
    update public.facilities set
      total_physical_courts = coalesce(total_physical_courts, v_courts),
      default_pickleball_courts = coalesce(default_pickleball_courts, v_pb),
      has_lights = coalesce(has_lights, (p_attrs ->> 'lit')::boolean),
      hours_rule = coalesce(hours_rule, p_attrs ->> 'hours_rule'),
      hours_note = coalesce(hours_note, left(p_attrs ->> 'hours_note', 300)),
      name = case when name = 'Pickleball courts' and trim(p_name) <> 'Pickleball courts' then left(trim(p_name), 160) else name end,
      existence_confidence = least(1, existence_confidence + 0.1)
    where id = v_existing;
    perform private.fill_unknown_access(v_existing, p_attrs);
    return 'merged';
  end if;

  insert into public.facilities (name, location, address, city, state, postal_code, time_zone,
                                 total_physical_courts, default_pickleball_courts, court_type, indoor_outdoor,
                                 has_lights, play_system, hours_rule, hours_note, source, source_last_updated,
                                 existence_status, existence_confidence)
  values (left(trim(p_name), 160), v_pt, p_attrs ->> 'address', p_attrs ->> 'city', p_attrs ->> 'state', p_attrs ->> 'postal_code',
          p_attrs ->> 'time_zone', v_courts, coalesce(v_pb, v_courts),
          coalesce(p_attrs ->> 'court_type', 'unknown'), coalesce(p_attrs ->> 'indoor_outdoor', 'outdoor'),
          (p_attrs ->> 'lit')::boolean, coalesce(p_attrs ->> 'play_system', 'unknown'),
          p_attrs ->> 'hours_rule', left(p_attrs ->> 'hours_note', 300),
          p_source, now(), coalesce(p_attrs ->> 'existence_status', 'partially_verified'),
          coalesce((p_attrs ->> 'existence_confidence')::numeric, 0.6))
  returning id into v_id;

  insert into public.facility_access (facility_id, access_type, access_notes, reservation_required, reservation_available,
                                      verification_status, confidence)
  values (v_id, coalesce(p_attrs ->> 'access_type', 'unknown'), p_attrs ->> 'access_notes',
          (p_attrs ->> 'reservation_required')::boolean, (p_attrs ->> 'reservation_available')::boolean,
          case when p_attrs ? 'access_type' then 'partially_verified' else 'pending' end,
          case when p_attrs ? 'access_type' then 0.5 else 0 end);
  insert into public.facility_costs (facility_id, cost_type, day_pass_price, pricing_notes)
  values (v_id, coalesce(p_attrs ->> 'cost_type', 'unknown'), (p_attrs ->> 'day_pass_price')::numeric, p_attrs ->> 'pricing_notes');
  insert into public.facility_sources (facility_id, source, external_id, raw) values (v_id, p_source, p_external_id, p_attrs);
  return 'inserted';
end $$;

revoke execute on function public.import_facility(text, text, text, double precision, double precision, jsonb) from public, anon, authenticated;
grant execute on function public.import_facility(text, text, text, double precision, double precision, jsonb) to service_role;
