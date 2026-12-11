-- Passive check-ins (Priority 1): opening the app at a court records an anonymous presence event; repeated
-- opens (before/between/after games) extend a visit, giving session durations without anyone answering a
-- question. Each new visit also contributes a skill observation from the player's self-assessed rating, so
-- court difficulty is learned passively. Plus KPI views for building the core features from real usage.
set search_path = public, extensions;

alter table public.profiles
  add column if not exists rating_status text check (rating_status in ('self_assessed', 'unrated', 'skipped')),
  add column if not exists share_checkins boolean not null default true;

alter table public.visits drop constraint if exists visits_detection_method_check;
alter table public.visits add constraint visits_detection_method_check
  check (detection_method in ('foreground', 'region_monitoring', 'report', 'app_open', 'game'));

create table if not exists public.presence_events (
  id bigint generated always as identity primary key,
  facility_id uuid not null references public.facilities (id) on delete cascade,
  user_id uuid references auth.users (id) on delete set null,
  event text not null check (event in ('open', 'foreground', 'background', 'game_start', 'game_end')),
  location_verified boolean not null,
  at timestamptz not null default now()
);
create index if not exists presence_events_facility_at on public.presence_events (facility_id, at desc);
create index if not exists presence_events_user_at on public.presence_events (user_id, at desc);
alter table public.presence_events enable row level security;   -- no client policies: RPC + aggregates only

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
    'presence', jsonb_build_object('players_30m', (select count(distinct pe.user_id) from public.presence_events pe
        where pe.facility_id = f.id and pe.location_verified and pe.at > p_now - interval '30 minutes')),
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

create or replace function public.record_presence(
  p_facility_id uuid, p_event text,
  p_latitude double precision default null, p_longitude double precision default null,
  p_accuracy_m double precision default null, p_fix_age_seconds double precision default null
) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare
  v_uid uuid := private.require_user();
  v_fac public.facilities;
  v_verified boolean := false;
  v_visit public.visits;
  v_new boolean := false;
  v_band text;
begin
  if p_event not in ('open', 'foreground', 'background', 'game_start', 'game_end') then
    raise exception 'invalid presence event' using errcode = '22023';
  end if;
  if not coalesce((select share_checkins from public.profiles where id = v_uid), true) then
    return jsonb_build_object('recorded', false, 'reason', 'disabled');
  end if;
  select * into v_fac from public.facilities where id = p_facility_id and existence_status not in ('rejected', 'closed');
  if not found then return jsonb_build_object('recorded', false, 'reason', 'facility_not_found'); end if;

  if p_latitude is not null and p_longitude is not null and private.valid_point(p_latitude, p_longitude) then
    v_verified := coalesce(p_accuracy_m, 9999) <= 150 and coalesce(p_fix_age_seconds, 9999) <= 300
              and st_distance(private.make_point(p_latitude, p_longitude), v_fac.location)
                  <= private.config_num('report_radius_m', 250) + least(coalesce(p_accuracy_m, 0), 75);
  end if;
  if not v_verified then return jsonb_build_object('recorded', false, 'reason', 'not_nearby'); end if;

  -- Throttle duplicates (e.g. rapid foreground/background flips).
  if exists (select 1 from public.presence_events where user_id = v_uid and facility_id = p_facility_id
             and event = p_event and at > now() - interval '2 minutes') then
    return jsonb_build_object('recorded', false, 'reason', 'throttled');
  end if;
  insert into public.presence_events (facility_id, user_id, event, location_verified) values (p_facility_id, v_uid, p_event, true);

  -- Extend the current visit (last activity within 3 h and under 9 h long) or start a new one.
  select * into v_visit from public.visits
  where user_id = v_uid and facility_id = p_facility_id and detection_method = 'app_open'
    and coalesce(departure_at, arrival_at) > now() - interval '3 hours'
    and arrival_at > now() - interval '9 hours'
  order by arrival_at desc limit 1 for update;
  if found then
    if now() > v_visit.arrival_at + interval '1 minute' then
      update public.visits set departure_at = now() where id = v_visit.id;
    end if;
  else
    insert into public.visits (facility_id, user_id, arrival_at, detection_method, confidence)
    values (p_facility_id, v_uid, now(), 'app_open', 0.6) returning * into v_visit;
    v_new := true;
    -- Passive court-difficulty signal: the player's self-assessed level, once per visit.
    select skill_band into v_band from public.profiles where id = v_uid;
    if v_band is not null and v_band <> 'unknown' then
      insert into public.skill_observations (facility_id, user_id, band, trust_weight) values (p_facility_id, v_uid, v_band, 0.4);
    end if;
  end if;
  return jsonb_build_object('recorded', true, 'visit_id', v_visit.id, 'new_visit', v_new);
end $$;

drop function if exists public.upsert_profile(text, text, boolean, boolean, boolean);
create or replace function public.upsert_profile(
  p_skill_band text default 'unknown', p_cost_preference text default 'no_preference',
  p_prefers_competitive boolean default null, p_wants_beginner_friendly boolean default false,
  p_passive_visits_enabled boolean default false, p_rating_status text default null,
  p_share_checkins boolean default true
) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_user(); r public.profiles;
begin
  insert into public.profiles as pr (id, skill_band, cost_preference, prefers_competitive, wants_beginner_friendly,
                                     passive_visits_enabled, rating_status, share_checkins)
  values (v_uid, p_skill_band, p_cost_preference, p_prefers_competitive, p_wants_beginner_friendly,
          p_passive_visits_enabled, p_rating_status, p_share_checkins)
  on conflict (id) do update set skill_band = excluded.skill_band, cost_preference = excluded.cost_preference,
    prefers_competitive = excluded.prefers_competitive, wants_beginner_friendly = excluded.wants_beginner_friendly,
    passive_visits_enabled = excluded.passive_visits_enabled,
    rating_status = coalesce(excluded.rating_status, pr.rating_status), share_checkins = excluded.share_checkins
  returning * into r;
  return to_jsonb(r) - 'id';
end $$;

create or replace function public.log_event(p_event text, p_facility_id uuid default null, p_props jsonb default '{}'::jsonb)
returns void
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
begin
  if p_event not in ('map_search', 'facility_open', 'directions_tap', 'prediction_view', 'report_submitted', 'court_added',
                     'court_confirmed', 'edit_suggested', 'prompt_shown', 'prompt_completed', 'prompt_dismissed',
                     'filters_changed', 'region_discovery',
                     -- added for first-release KPIs
                     'app_open', 'app_background', 'checkin', 'onboarding_completed', 'rating_set', 'recommendation_tap',
                     'sort_changed', 'search_result_tap', 'sign_in', 'account_deleted', 'game_started', 'game_logged',
                     'game_confirmed', 'friend_request_sent', 'friend_added', 'challenge_sent', 'post_sent', 'post_masked',
                     'post_blocked', 'post_reported', 'user_blocked', 'health_linked', 'nearby_players_shown') then
    return;
  end if;
  if octet_length(coalesce(p_props, '{}'::jsonb)::text) > 1024 then p_props := '{}'::jsonb; end if;
  insert into private.analytics_events (event, facility_id, props) values (p_event, p_facility_id, coalesce(p_props, '{}'::jsonb));
end $$;

-- KPI views (SQL editor / dashboards). Aggregates only; no user ids.
create or replace view private.kpi_app_daily as
  select date_trunc('day', created_at)::date as day, event, count(*) as events
  from private.analytics_events group by 1, 2;

create or replace view private.kpi_court_daily as
  select f.id as facility_id, f.name, d.day,
         (select count(distinct pe.user_id) from public.presence_events pe
            where pe.facility_id = f.id and pe.at::date = d.day) as checked_in_players,
         (select count(*) from public.occupancy_reports r where r.facility_id = f.id and r.reported_at::date = d.day) as busy_reports,
         (select round(avg(extract(epoch from v.departure_at - v.arrival_at) / 60)) from public.visits v
            where v.facility_id = f.id and v.arrival_at::date = d.day and v.departure_at is not null) as avg_session_minutes
  from public.facilities f
  cross join lateral (select distinct at::date as day from public.presence_events pe where pe.facility_id = f.id) d;

create or replace view private.kpi_court_difficulty as
  select f.id as facility_id, f.name, count(o.*) as observations,
         round(avg(case o.band when 'beginner' then 0 when '2.0-2.5' then 1 when '2.5-3.0' then 2 when '3.0-3.5' then 3
                                when '3.5-4.0' then 4 when '4.0-4.5' then 5 when '4.5+' then 6 end), 2) as avg_level_index,
         case when avg(case o.band when 'beginner' then 0 when '2.0-2.5' then 1 when '2.5-3.0' then 2 when '3.0-3.5' then 3
                                   when '3.5-4.0' then 4 when '4.0-4.5' then 5 when '4.5+' then 6 end) < 2.5 then 'beginner'
              when avg(case o.band when 'beginner' then 0 when '2.0-2.5' then 1 when '2.5-3.0' then 2 when '3.0-3.5' then 3
                                   when '3.5-4.0' then 4 when '4.0-4.5' then 5 when '4.5+' then 6 end) < 4.0 then 'intermediate'
              else 'advanced' end as difficulty
  from public.facilities f join public.skill_observations o on o.facility_id = f.id and o.observed_at > now() - interval '180 days'
  group by f.id, f.name;

revoke execute on function public.record_presence(uuid, text, double precision, double precision, double precision, double precision) from public, anon;
grant execute on function public.record_presence(uuid, text, double precision, double precision, double precision, double precision) to authenticated;
revoke execute on function public.upsert_profile(text, text, boolean, boolean, boolean, text, boolean) from public, anon;
grant execute on function public.upsert_profile(text, text, boolean, boolean, boolean, text, boolean) to authenticated;
revoke execute on function public.log_event(text, uuid, jsonb) from public;
grant execute on function public.log_event(text, uuid, jsonb) to anon, authenticated;
revoke execute on function private.facility_json(public.facilities, boolean, text, timestamptz) from public, anon, authenticated;
