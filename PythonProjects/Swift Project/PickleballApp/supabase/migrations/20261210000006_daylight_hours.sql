-- Daylight-based park hours. Many parks are open "dawn to dusk" by ordinance (e.g. Loudoun County
-- Ordinance 1092.03), which a fixed clock time can't express; the app computes dawn/dusk per court location.
-- Fixed rows in facility_hours still take precedence when present.
set search_path = public, extensions;

alter table public.facilities
  add column if not exists hours_rule text
    check (hours_rule in ('dawn_to_dusk', 'dawn_to_dusk_except_lit', 'sunrise_to_sunset')),
  add column if not exists hours_note text check (char_length(hours_note) <= 300);

create or replace function private.facility_json(f public.facilities, p_entitled boolean, p_tz text, p_now timestamptz)
returns jsonb language sql stable set search_path = public, extensions, pg_temp as $$
  select jsonb_build_object(
    'id', f.id, 'name', f.name, 'latitude', f.latitude, 'longitude', f.longitude,
    'address', f.address, 'city', f.city, 'state', f.state, 'postal_code', f.postal_code,
    'time_zone', coalesce(f.time_zone, p_tz),
    'total_physical_courts', f.total_physical_courts, 'default_pickleball_courts', f.default_pickleball_courts,
    'court_type', f.court_type, 'indoor_outdoor', f.indoor_outdoor,
    'has_lights', f.has_lights, 'has_restrooms', f.has_restrooms, 'has_water', f.has_water, 'has_parking', f.has_parking,
    'play_system', f.play_system, 'typical_game_minutes', f.typical_game_minutes, 'source', f.source,
    'existence_status', f.existence_status, 'existence_confidence', f.existence_confidence,
    'access', (select jsonb_build_object(
        'access_type', a.access_type, 'access_notes', a.access_notes, 'reservation_required', a.reservation_required,
        'reservation_available', a.reservation_available, 'permit_required', a.permit_required,
        'verification_status', a.verification_status, 'confidence', a.confidence, 'last_verified_at', a.last_verified_at)
      from public.facility_access a where a.facility_id = f.id),
    'cost', (select jsonb_build_object(
        'cost_type', c.cost_type, 'day_pass_price', c.day_pass_price, 'reservation_fee', c.reservation_fee,
        'pricing_notes', c.pricing_notes, 'last_verified_at', c.last_verified_at)
      from public.facility_costs c where c.facility_id = f.id),
    'hours_rule', f.hours_rule, 'hours_note', f.hours_note,
    'hours', coalesce((select jsonb_agg(jsonb_build_object(
        'day_of_week', h.day_of_week, 'opens', left(h.opens::text, 5), 'closes', left(h.closes::text, 5), 'notes', h.notes)
        order by h.day_of_week, h.opens)
      from public.facility_hours h where h.facility_id = f.id), '[]'::jsonb),
    'blackouts', coalesce((select jsonb_agg(jsonb_build_object(
        'id', b.id, 'start_at', b.start_at, 'end_at', b.end_at, 'reason', b.reason, 'description', b.description,
        'verification_status', b.verification_status, 'confidence', b.confidence, 'courts_affected', b.courts_affected)
        order by b.start_at)
      from public.facility_blackouts b
      where b.facility_id = f.id and b.end_at > p_now and b.start_at < p_now + interval '7 days'
        and b.verification_status <> 'rejected'), '[]'::jsonb),
    'overrides', coalesce((select jsonb_agg(jsonb_build_object(
        'id', o.id, 'kind', o.kind, 'value', o.value, 'note', o.note, 'starts_at', o.starts_at, 'expires_at', o.expires_at,
        'report_count', o.report_count, 'confidence', round(o.confidence, 2), 'verified', o.verified))
      from public.facility_operational_overrides o
      where o.facility_id = f.id and o.expires_at > p_now and o.starts_at <= p_now), '[]'::jsonb),
    'surface', (select jsonb_build_object('condition', s.condition, 'age_minutes', round(s.age, 1),
                                          'report_count', s.n, 'confidence', round(least(1, s.w / 1.5), 2))
      from (select condition,
                   (extract(epoch from p_now - max(reported_at)) / 60)::numeric as age,
                   count(*) as n,
                   sum(trust_weight * exp(-ln(2) * extract(epoch from p_now - reported_at) / 3600))::numeric as w
            from public.surface_reports
            where facility_id = f.id and reported_at > p_now - interval '3 hours' and expires_at > p_now
            group by condition order by w desc limit 1) s),
    'skill', (select case when count(*) = 0 then null else jsonb_build_object(
                'bands', jsonb_agg(jsonb_build_object('band', x.band, 'weight', round(x.w, 2))),
                'observation_count', sum(x.n), 'newest_days_ago', round(min(x.newest), 1)) end
      from (select band, count(*) as n,
                   sum(trust_weight * exp(-ln(2) * extract(epoch from p_now - observed_at) / 86400 / 90))::numeric as w,
                   min(extract(epoch from p_now - observed_at) / 86400)::numeric as newest
            from public.skill_observations
            where facility_id = f.id and observed_at > p_now - interval '365 days'
            group by band) x),
    'culture', coalesce((select jsonb_agg(jsonb_build_object('tag', c.tag, 'share', round(c.share, 2), 'observation_count', c.n))
      from (select tag, count(distinct user_id) as n,
                   count(distinct user_id)::numeric / nullif((
                     select count(distinct p2.user_id) from public.play_culture_observations p2
                     where p2.facility_id = f.id and p2.observed_at > p_now - interval '365 days'), 0) as share
            from public.play_culture_observations
            where facility_id = f.id and observed_at > p_now - interval '365 days'
            group by tag) c), '[]'::jsonb),
    'historical_now', (select jsonb_build_object(
        'day_of_week', a.day_of_week, 'bucket', a.bucket, 'sample_count', a.sample_count,
        'avg_occupancy', round(a.avg_occupancy, 3), 'median_wait_minutes', a.median_wait_minutes, 'variance', a.variance)
      from public.occupancy_aggregates a,
           lateral (select p_now at time zone coalesce(f.time_zone, p_tz) as lt) t
      where a.facility_id = f.id
        and a.day_of_week = extract(dow from t.lt)
        and a.bucket = extract(hour from t.lt)::int * 2 + case when extract(minute from t.lt) >= 30 then 1 else 0 end),
    'session_stats', (select jsonb_build_object('median_minutes', s.median_minutes, 'p25_minutes', s.p25_minutes,
                                                'p75_minutes', s.p75_minutes, 'sample_count', s.sample_count)
      from public.session_duration_aggregates s where s.facility_id = f.id and s.sample_count >= 10),
    'live', case when p_entitled then jsonb_build_object('observations', coalesce((
        select jsonb_agg(o.obj order by o.age) from (
          (select extract(epoch from p_now - r.reported_at) / 60 as age, jsonb_build_object(
              'kind', 'occupancy', 'age_minutes', round((extract(epoch from p_now - r.reported_at) / 60)::numeric, 1),
              'status', r.status, 'occupied_courts', r.occupied_courts, 'groups_waiting', r.groups_waiting,
              'weight', round(r.trust_weight, 1), 'location_verified', r.location_verified) as obj
           from public.occupancy_reports r
           where r.facility_id = f.id and r.reported_at > p_now - interval '3 hours' and r.expires_at > p_now
             and r.trust_weight >= 0.05
           order by r.reported_at desc limit 20)
          union all
          (select extract(epoch from p_now - p.reported_at) / 60, jsonb_build_object(
              'kind', 'paddle_stack', 'age_minutes', round((extract(epoch from p_now - p.reported_at) / 60)::numeric, 1),
              'paddles', coalesce(p.paddles, case p.level when 'none' then 0 when 'short' then 4 when 'medium' then 9 else 16 end),
              'weight', round(p.trust_weight, 1), 'location_verified', p.location_verified)
           from public.paddle_stack_reports p
           where p.facility_id = f.id and p.reported_at > p_now - interval '3 hours' and p.expires_at > p_now
             and p.trust_weight >= 0.05
           order by p.reported_at desc limit 10)
        ) o), '[]'::jsonb)) else null end
  )
$$;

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
      source_last_updated = now()
    where id = v_existing;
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
      existence_confidence = least(1, existence_confidence + 0.1)
    where id = v_existing;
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
revoke execute on function private.facility_json(public.facilities, boolean, text, timestamptz) from public, anon, authenticated;
grant execute on function public.import_facility(text, text, text, double precision, double precision, jsonb) to service_role;
