-- Behavioural tests for RPCs, trust logic and RLS. Runs on Supabase (`supabase test db` via psql) and on the
-- local PostGIS harness. Each block raises on failure.
set search_path = public, extensions;

insert into auth.users (id, created_at) values
  ('11111111-1111-4111-8111-111111111111', now() - interval '30 days'),
  ('22222222-2222-4222-8222-222222222222', now() - interval '30 days'),
  ('33333333-3333-4333-8333-333333333333', now() - interval '30 days'),
  ('44444444-4444-4444-8444-444444444444', now() - interval '30 days');

create or replace function pg_temp.as_user(p uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', '{"is_anonymous":false}', false);
  perform set_config('request.jwt.claim.sub', coalesce(p::text, ''), false);
  if p is null then set role anon; else set role authenticated; end if;
end $$;
grant execute on function pg_temp.as_user(uuid) to anon, authenticated;

-- 1. Anonymous nearby query returns seeded facilities with sub-objects, nearest first.
do $$
declare r jsonb;
begin
  perform pg_temp.as_user(null);
  r := public.nearby_facilities(38.80, -77.36, 38.90, -77.24, 50, 'America/New_York');
  assert jsonb_array_length(r) >= 9, 'expected seeded Fairfax facilities, got ' || jsonb_array_length(r);
  assert r -> 0 -> 'access' ->> 'access_type' is not null, 'access sub-object missing';
  assert jsonb_typeof(r -> 0 -> 'hours') = 'array', 'hours missing';
  assert (select count(*) from jsonb_array_elements(r) e where e ->> 'name' = 'Laurel Creek Park') = 1, 'Laurel Creek missing';
  reset role;
end $$;

-- 2. Oversized bounding boxes are rejected (cost control).
do $$
begin
  perform public.nearby_facilities(30, -90, 40, -70);
  raise exception 'expected bbox rejection';
exception when sqlstate '22023' then null;
end $$;

-- 3. RLS: raw observations are invisible; direct writes are denied.
do $$
declare n int;
begin
  perform pg_temp.as_user('11111111-1111-4111-8111-111111111111');
  begin
    insert into public.facilities (name, location) values ('Hack', 'SRID=4326;POINT(-77 38)');
    raise exception 'direct insert should be denied';
  exception when insufficient_privilege then null;
  end;
  begin
    update public.facility_access set verification_status = 'verified';
    raise exception 'direct update should be denied';
  exception when insufficient_privilege then null;
  end;
  select count(*) into n from public.occupancy_reports; assert n = 0, 'occupancy_reports must not be readable';
  select count(*) into n from public.contributor_status where user_id <> auth.uid(); assert n = 0;
  reset role;
end $$;

-- 4. Location-verified occupancy report accepted; far-away rejected; cooldown enforced.
do $$
declare r jsonb; fid uuid;
begin
  select id into fid from public.facilities where name = 'Laurel Creek Park';
  perform pg_temp.as_user('11111111-1111-4111-8111-111111111111');
  r := public.submit_live_report(fid, 'occupancy', 'all_full', null, 2, 38.8463, -77.3065, 12, 5, false, gen_random_uuid());
  assert (r ->> 'accepted')::boolean and (r ->> 'location_verified')::boolean, 'nearby report should be accepted: ' || r;
  assert r ->> 'insights_until' is not null, 'contributor insights should be granted';
  r := public.submit_live_report(fid, 'occupancy', 'courts_open', null, null, 38.8463, -77.3065, 12, 5, false, gen_random_uuid());
  assert r ->> 'reason' = 'too_soon', 'cooldown expected: ' || r;
  perform pg_temp.as_user('22222222-2222-4222-8222-222222222222');
  r := public.submit_live_report(fid, 'occupancy', 'courts_open', null, null, 38.70, -77.30, 12, 5, false, gen_random_uuid());
  assert r ->> 'reason' = 'not_nearby', '12 miles away must be rejected: ' || r;
  reset role;
end $$;

-- 5. Integrity: simulated location in production is down-weighted (internal only).
do $$
declare r jsonb; fid uuid; w numeric;
begin
  update public.app_config set value = '"production"' where key = 'environment';
  select id into fid from public.facilities where name = 'Cedar Run Pickleball Complex';
  perform pg_temp.as_user('22222222-2222-4222-8222-222222222222');
  r := public.submit_live_report(fid, 'paddle_stack', 'long', 20, null, 38.8212, -77.2651, 10, 3, true, null);
  reset role;
  select trust_weight into w from public.paddle_stack_reports where facility_id = fid order by reported_at desc limit 1;
  assert w < 0.3, 'simulated location should be down-weighted, got ' || w;
  update public.app_config set value = '"development"' where key = 'environment';
end $$;

-- 6. Live gating: non-contributors get no live detail; contributors do.
do $$
declare r jsonb;
begin
  update public.app_config set value = 'true' where key = 'live_gating_enabled';
  perform pg_temp.as_user('33333333-3333-4333-8333-333333333333');
  r := public.nearby_facilities(38.84, -77.32, 38.85, -77.30);
  assert (select e -> 'live' from jsonb_array_elements(r) e where e ->> 'name' = 'Laurel Creek Park') = 'null'::jsonb,
    'non-contributor must not see live detail';
  perform pg_temp.as_user('11111111-1111-4111-8111-111111111111');
  r := public.nearby_facilities(38.84, -77.32, 38.85, -77.30);
  assert jsonb_array_length((select e -> 'live' -> 'observations' from jsonb_array_elements(r) e where e ->> 'name' = 'Laurel Creek Park')) = 1,
    'contributor should see live observation';
  reset role;
  update public.app_config set value = 'false' where key = 'live_gating_enabled';
end $$;

-- 7. Add court: duplicate detection, then creation of a genuinely new court.
do $$
declare r jsonb; new_id uuid;
begin
  perform pg_temp.as_user('11111111-1111-4111-8111-111111111111');
  r := public.submit_facility(38.8464, -77.3066, 'Laurel Creek Pk');
  assert r ->> 'status' = 'duplicate_candidates', 'duplicate expected: ' || r;
  assert r -> 'candidates' -> 0 ->> 'name' = 'Laurel Creek Park';
  r := public.submit_facility(38.8000, -77.4000, 'Brookside HOA Courts', 2, 'pickleball_lined_tennis', 'outdoor', null,
                              'hoa', 'unknown', 'unknown', null, null, false, 38.8001, -77.4001, 10);
  assert r ->> 'status' = 'created', 'creation expected: ' || r;
  new_id := (r ->> 'facility_id')::uuid;
  assert (select existence_status from public.facilities where id = new_id) = 'community_reported';
  reset role;

  -- 8. Two independent location-verified confirmations → partially verified.
  perform pg_temp.as_user('22222222-2222-4222-8222-222222222222');
  perform public.confirm_facility(new_id, true, 38.8001, -77.4001, 10, 5);
  perform pg_temp.as_user('33333333-3333-4333-8333-333333333333');
  r := public.confirm_facility(new_id, true, 38.8001, -77.4001, 10, 5);
  assert r ->> 'existence_status' = 'partially_verified', 'expected partially_verified: ' || r;
  perform pg_temp.as_user('11111111-1111-4111-8111-111111111111');
  r := public.confirm_facility(new_id, true, 38.8001, -77.4001, 10, 5);
  assert r ->> 'reason' = 'own_submission', 'submitter cannot self-confirm';
  reset role;
end $$;

-- 9. Negative reports propagate fast: one → warning, two independent → unavailable.
do $$
declare r jsonb; fid uuid;
begin
  select id into fid from public.facilities where name = 'Oak Hollow Community Courts';
  perform pg_temp.as_user('33333333-3333-4333-8333-333333333333');
  r := public.report_facility_issue(fid, 'locked_gates', 'Chain on gate', 38.8304, -77.3291, 10, 5);
  assert r ->> 'state' = 'warning', 'single report should warn: ' || r;
  perform pg_temp.as_user('44444444-4444-4444-8444-444444444444');
  r := public.report_facility_issue(fid, 'locked_gates', null, 38.8304, -77.3291, 10, 5);
  assert r ->> 'state' = 'unavailable', 'two reports should mark unavailable: ' || r;
  reset role;
  assert (select existence_status from public.facilities where id = fid) <> 'closed', 'must never close on reports alone';
end $$;

-- 10. Suggest-an-edit: low-risk edit applies after two verified supporters.
do $$
declare r jsonb; fid uuid;
begin
  select id into fid from public.facilities where name = 'Willow Pond Park';
  perform pg_temp.as_user('11111111-1111-4111-8111-111111111111');
  r := public.suggest_edit(fid, 'amenities_changed', '{"has_lights": true}', null, 38.8793, -77.3012, 10);
  assert r ->> 'status' = 'recorded';
  perform pg_temp.as_user('22222222-2222-4222-8222-222222222222');
  r := public.suggest_edit(fid, 'amenities_changed', '{"has_lights": true}', null, 38.8793, -77.3012, 10);
  assert r ->> 'status' = 'applied', 'expected applied: ' || r;
  reset role;
  assert (select has_lights from public.facilities where id = fid), 'lights should now be recorded';
end $$;

-- 11. Search by name, city and ZIP-less fuzzy match.
do $$
declare r jsonb;
begin
  perform pg_temp.as_user(null);
  r := public.search_facilities('laurel creek', 38.85, -77.3);
  assert r -> 0 ->> 'name' = 'Laurel Creek Park', 'search failed: ' || coalesce(r::text, 'null');
  r := public.search_facilities('Cupertino');
  assert jsonb_array_length(r) >= 4, 'city search failed';
  reset role;
end $$;

-- 12. Facility detail, aggregation & retention jobs run cleanly.
do $$
declare r jsonb; fid uuid;
begin
  select id into fid from public.facilities where name = 'Laurel Creek Park';
  perform private.refresh_occupancy_aggregates();
  perform private.archive_raw_observations();
  perform private.corroborate_closures();
  perform pg_temp.as_user(null);
  r := public.facility_detail(fid, 'America/New_York');
  assert r -> 'facility' ->> 'name' = 'Laurel Creek Park';
  assert jsonb_array_length(r -> 'week_buckets') >= 1, 'aggregates expected';
  assert r -> 'facility' -> 'skill' ->> 'observation_count' is not null, 'skill summary expected';
  reset role;
end $$;

-- 13. Region cold-start throttling: fresh cells are served from cache, not re-imported.
do $$
declare r jsonb;
begin
  r := public.region_claim_import('dqbv');
  assert r ->> 'action' = 'import';
  perform public.region_finish_import('dqbv', (r ->> 'log_id')::bigint, 'imported', 10, 8, 2);
  r := public.region_claim_import('dqbv');
  assert r ->> 'action' = 'fresh', 'fresh cell must not re-import: ' || r;
end $$;

-- 14. Anonymous callers cannot write.
do $$
begin
  perform pg_temp.as_user(null);
  begin
    perform public.submit_live_report(gen_random_uuid(), 'occupancy', 'courts_open');
    raise exception 'anon write should fail';
  exception when insufficient_privilege then null;
  end;
  reset role;
end $$;

-- 15. Daylight hours: import accepts a rule + note; the app receives them; invalid rules are rejected.
do $$
declare r jsonb; fid uuid;
begin
  perform public.import_facility('county:test', 'daylight-1', 'Sunny Park', 38.9500, -77.5000,
    '{"hours_rule":"dawn_to_dusk_except_lit","hours_note":"Dawn to dusk by ordinance"}');
  perform pg_temp.as_user(null);
  r := public.nearby_facilities(38.94, -77.51, 38.96, -77.49);
  assert (select e ->> 'hours_rule' from jsonb_array_elements(r) e where e ->> 'name' = 'Sunny Park') = 'dawn_to_dusk_except_lit',
    'hours_rule should reach the app';
  assert (select e ->> 'hours_note' from jsonb_array_elements(r) e where e ->> 'name' = 'Sunny Park') = 'Dawn to dusk by ordinance';
  reset role;
  begin
    perform public.import_facility('county:test', 'daylight-2', 'Bad Park', 38.9600, -77.5200, '{"hours_rule":"always"}');
    raise exception 'invalid hours_rule should be rejected';
  exception when check_violation then null;
  end;
end $$;

-- 16. Re-import renames generic 'Pickleball courts' and fills unknown access, but never overwrites real values.
do $$
declare fid uuid;
begin
  perform public.import_facility('osm', 'way/990001', 'Pickleball courts', 38.7000, -77.6000, '{}');
  select facility_id into fid from public.facility_sources where source = 'osm' and external_id = 'way/990001';
  assert (select access_type from public.facility_access where facility_id = fid) = 'unknown';
  perform public.import_facility('osm', 'way/990001', 'Oak Ridge community courts', 38.7000, -77.6000, '{"access_type":"hoa"}');
  assert (select name from public.facilities where id = fid) = 'Oak Ridge community courts', 'generic name should be replaced';
  assert (select access_type from public.facility_access where facility_id = fid) = 'hoa', 'unknown access should be filled';
  perform public.import_facility('osm', 'way/990001', 'Something Else', 38.7000, -77.6000, '{"access_type":"private"}');
  assert (select name from public.facilities where id = fid) = 'Oak Ridge community courts', 'real names are never overwritten';
  assert (select access_type from public.facility_access where facility_id = fid) = 'hoa', 'known access is never overwritten';
end $$;

-- 17. Passive check-ins: at-court only, opt-out respected, visits extended, live count + passive difficulty.
do $$
declare r jsonb; fid uuid; v uuid; n int; skills_before int;
begin
  select id into fid from public.facilities where name = 'Laurel Creek Park';
  select count(*) into skills_before from public.skill_observations where facility_id = fid;  -- as admin (RLS hides it from users)
  perform pg_temp.as_user('44444444-4444-4444-8444-444444444444');
  perform public.upsert_profile('3.5-4.0', 'no_preference', null, false, false, 'self_assessed', true);
  r := public.record_presence(fid, 'open', 38.70, -77.30, 10, 5);
  assert r ->> 'reason' = 'not_nearby', 'far away must not check in: ' || r;
  r := public.record_presence(fid, 'open', 38.8463, -77.3065, 10, 5);
  assert (r ->> 'recorded')::boolean and (r ->> 'new_visit')::boolean, 'first open starts a visit: ' || r;
  v := (r ->> 'visit_id')::uuid;
  reset role;
  assert (select count(*) from public.skill_observations where facility_id = fid) = skills_before + 1, 'self-rating feeds court difficulty';
  update public.visits set arrival_at = now() - interval '70 minutes' where id = v;  -- simulate playing for a while
  perform pg_temp.as_user('44444444-4444-4444-8444-444444444444');
  r := public.record_presence(fid, 'background', 38.8463, -77.3065, 10, 5);
  assert (r ->> 'recorded')::boolean and not (r ->> 'new_visit')::boolean and (r ->> 'visit_id')::uuid = v, 'later open extends the visit: ' || r;
  reset role;
  assert (select departure_at is not null from public.visits where id = v), 'visit gets a departure time';
  perform pg_temp.as_user(null);
  r := public.nearby_facilities(38.84, -77.32, 38.85, -77.30);
  select (e -> 'presence' ->> 'players_30m')::int into n from jsonb_array_elements(r) e where e ->> 'name' = 'Laurel Creek Park';
  assert n >= 1, 'live check-in count should be visible';
  reset role;
  perform pg_temp.as_user('44444444-4444-4444-8444-444444444444');
  perform public.upsert_profile('3.5-4.0', 'no_preference', null, false, false, null, false);
  r := public.record_presence(fid, 'game_start', 38.8463, -77.3065, 10, 5);
  assert r ->> 'reason' = 'disabled', 'opt-out must be respected: ' || r;
  reset role;
  perform public.log_event('checkin', fid, '{"new_visit":true}');
  assert (select count(*) from private.kpi_app_daily where event = 'checkin') >= 1, 'KPI view should count events';
end $$;

-- 18. Text validation: profanity masked, slurs and disguised slurs blocked, innocent words untouched.
do $$
declare m jsonb;
begin
  m := private.moderate_text('Great game, see you at 6');            assert m ->> 'action' = 'ok' and m ->> 'text' = 'Great game, see you at 6';
  m := private.moderate_text('that was fucking awesome');            assert m ->> 'action' = 'masked' and m ->> 'text' = 'that was ******* awesome', m::text;
  m := private.moderate_text('what a sh1t serve!');                  assert m ->> 'text' = 'what a **** serve!', m::text;
  m := private.moderate_text('Niger, the country, as I said');       assert m ->> 'action' = 'ok', 'no false positive on Niger: ' || m::text;
  m := private.moderate_text('Class pass grass');                    assert m ->> 'action' = 'ok', m::text;
  m := private.moderate_text('you are a f a g g o t');               assert m ->> 'action' = 'blocked', 'spaced letters: ' || m::text;
  m := private.moderate_text('total r3tard');                        assert m ->> 'action' = 'blocked', 'leetspeak: ' || m::text;
  m := private.moderate_text('go kill yourself');                    assert m ->> 'action' = 'blocked', 'phrase across words: ' || m::text;
  m := private.moderate_text('fire retardant on the court');         assert m ->> 'action' = 'ok', 'retardant is fine: ' || m::text;
end $$;

-- 19. Social needs a real account; friends via code; blocks hide everything.
insert into auth.users (id, created_at) values ('55555555-5555-4555-8555-555555555555', now() - interval '30 days'),
                                                ('66666666-6666-4666-8666-666666666666', now() - interval '30 days');
create or replace function pg_temp.as_anon(p uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', '{"is_anonymous":true}', false);
  perform set_config('request.jwt.claim.sub', p::text, false);
  set role authenticated;
end $$;
grant execute on function pg_temp.as_anon(uuid) to authenticated;
do $$
declare r jsonb; code5 text; req uuid;
begin
  perform pg_temp.as_anon('66666666-6666-4666-8666-666666666666');
  begin
    perform public.send_friend_request('XXXX');
    raise exception 'anonymous users must not use social features';
  exception when sqlstate '28000' then null;
  end;
  reset role;
  perform pg_temp.as_user('55555555-5555-4555-8555-555555555555');
  r := public.update_social_profile('Sam', null, null);             assert (r ->> 'ok')::boolean;
  r := public.update_social_profile('fag', null, null);             assert r ->> 'reason' = 'name_not_allowed', r::text;
  code5 := (public.my_profile()) ->> 'friend_code';                  assert char_length(code5) = 8;
  reset role;
  perform pg_temp.as_user('11111111-1111-4111-8111-111111111111');
  perform public.update_social_profile('Alex', null, null);
  r := public.send_friend_request(code5);                            assert r ->> 'status' = 'sent', r::text;
  r := public.send_friend_request(code5);                            assert r ->> 'status' = 'pending', r::text;
  reset role;
  perform pg_temp.as_user('55555555-5555-4555-8555-555555555555');
  req := ((public.list_friends()) -> 'incoming' -> 0 ->> 'request_id')::uuid;
  r := public.respond_friend_request(req, true);                     assert (r ->> 'ok')::boolean;
  assert jsonb_array_length((public.list_friends()) -> 'friends') = 1, 'now friends';
  reset role;
end $$;

-- 20. Games: doubles with a friend + guests, score, opponent confirmation, Elo moves the right way.
do $$
declare r jsonb; gid uuid; ra numeric; rb numeric;
begin
  perform pg_temp.as_user('11111111-1111-4111-8111-111111111111');
  r := public.create_game((select id from public.facilities where name = 'Laurel Creek Park'), 'doubles',
        '[{"user_id":"11111111-1111-4111-8111-111111111111"},{"guest_name":"Pat"},{"user_id":"55555555-5555-4555-8555-555555555555"},{"guest_name":""}]', true);
  assert r ->> 'status' = 'created', r::text;
  gid := (r ->> 'game_id')::uuid;
  r := public.finish_game(gid, 11, 7);                               assert r ->> 'status' = 'pending', 'opponent must confirm: ' || r::text;
  reset role;
  perform pg_temp.as_user('55555555-5555-4555-8555-555555555555');
  assert ((public.my_games()) -> 0 ->> 'needs_my_confirmation')::boolean, 'opponent sees it needs confirmation';
  r := public.confirm_game(gid, true);                               assert r ->> 'status' = 'confirmed', r::text;
  reset role;
  select rating into ra from public.profiles where id = '11111111-1111-4111-8111-111111111111';
  select rating into rb from public.profiles where id = '55555555-5555-4555-8555-555555555555';
  assert ra > 1000 and rb < 1000, format('winner up, loser down: %s / %s', ra, rb);
  assert (select guest_name from public.game_players where game_id = gid and slot = 3) = 'Guest 4', 'blank guest gets default name';
  assert (select rated from public.games where id = gid), 'game rated once confirmed';
end $$;

-- 21. Court board: masking, slur → blocked + 1h mute, two reports hide, blocks hide, friends-only filter.
do $$
declare r jsonb; fid uuid; pid uuid;
begin
  select id into fid from public.facilities where name = 'Laurel Creek Park';
  perform pg_temp.as_user('55555555-5555-4555-8555-555555555555');
  r := public.post_message(fid, 'Need 2 for doubles at 6pm');        assert r ->> 'status' = 'posted', r::text;
  pid := (r ->> 'post_id')::uuid;
  r := public.post_message(fid, 'this wind is shit');                assert r ->> 'status' = 'masked' and r ->> 'text' = 'this wind is ****', r::text;
  r := public.post_message(fid, 'you r3tard');                       assert r ->> 'status' = 'blocked' and r ->> 'muted_until' is not null, r::text;
  r := public.post_message(fid, 'sorry');                            assert r ->> 'status' = 'muted', 'muted for an hour: ' || r::text;
  reset role;
  perform pg_temp.as_user('11111111-1111-4111-8111-111111111111');
  assert jsonb_array_length(public.list_posts(fid, true)) = 2, 'friend sees posts with friends-only filter';
  reset role;
  perform pg_temp.as_user('22222222-2222-4222-8222-222222222222');
  perform public.update_social_profile('Jo', null, null);
  assert jsonb_array_length(public.list_posts(fid, true)) = 0, 'non-friend sees nothing with friends-only filter';
  perform public.report_post(pid, 'spam');
  assert not exists (select 1 from jsonb_array_elements(public.list_posts(fid)) e where (e ->> 'id')::uuid = pid), 'reporter stops seeing it';
  reset role;
  perform pg_temp.as_user('33333333-3333-4333-8333-333333333333');
  perform public.update_social_profile('Kim', null, null);
  r := public.report_post(pid, null);                                assert (r ->> 'hidden')::boolean, 'two reports hide it for everyone';
  perform public.block_user('55555555-5555-4555-8555-555555555555');
  assert jsonb_array_length(public.list_posts(fid)) = 0, 'blocked user''s posts are hidden';
  reset role;
end $$;

-- 22. Anonymous → Apple account merge keeps contributions; account deletion removes the user.
do $$
declare t text; r jsonb;
begin
  insert into auth.users (id) values ('77777777-7777-4777-8777-777777777777'), ('88888888-8888-4888-8888-888888888888');
  insert into public.contributor_status (user_id, insights_until, qualifying_contributions) values ('77777777-7777-4777-8777-777777777777', now() + interval '5 days', 3);
  insert into public.skill_observations (facility_id, user_id, band) select id, '77777777-7777-4777-8777-777777777777', '3.0-3.5' from public.facilities limit 1;
  perform pg_temp.as_anon('77777777-7777-4777-8777-777777777777');
  t := public.create_merge_ticket();                                 assert t is not null;
  reset role;
  perform pg_temp.as_user('88888888-8888-4888-8888-888888888888');
  r := public.redeem_merge_ticket(t);                                assert (r ->> 'merged')::boolean, r::text;
  r := public.redeem_merge_ticket(t);                                assert not (r ->> 'merged')::boolean, 'tickets are single-use';
  reset role;
  assert (select count(*) from public.skill_observations where user_id = '88888888-8888-4888-8888-888888888888') = 1, 'contributions moved';
  assert (select qualifying_contributions from public.contributor_status where user_id = '88888888-8888-4888-8888-888888888888') = 3;
  perform pg_temp.as_user('88888888-8888-4888-8888-888888888888');
  r := public.delete_my_account();                                   assert (r ->> 'deleted')::boolean;
  reset role;
  assert not exists (select 1 from auth.users where id = '88888888-8888-4888-8888-888888888888'), 'account deleted';
  assert (select count(*) from public.skill_observations where user_id is null) >= 1, 'observations kept anonymously';
end $$;

-- 23. Friend messages: friends only, masking, slur → blocked + mute, unread counts, read on open, report hides, blocks hide.
insert into auth.users (id, created_at) values ('a7a7a7a7-7777-4777-8777-777777777777', now() - interval '30 days'),
                                                ('b8b8b8b8-8888-4888-8888-888888888888', now() - interval '30 days'),
                                                ('c9c9c9c9-9999-4999-8999-999999999999', now() - interval '30 days');
do $$
declare r jsonb; a uuid := 'a7a7a7a7-7777-4777-8777-777777777777'; b uuid := 'b8b8b8b8-8888-4888-8888-888888888888';
        c uuid := 'c9c9c9c9-9999-4999-8999-999999999999'; mid uuid;
begin
  perform pg_temp.as_user(c); perform public.update_social_profile('Casey', null, null); reset role;
  perform pg_temp.as_user(b); perform public.update_social_profile('Blake', null, null); reset role;
  perform pg_temp.as_user(a); perform public.update_social_profile('Avery', null, null);
  r := public.send_direct_message(b, 'hi');
  assert r ->> 'status' = 'not_friends', 'strangers cannot message: ' || r;
  reset role;
  insert into public.friendships (requester, addressee, status) values (a, b, 'accepted');

  perform pg_temp.as_user(a);
  r := public.send_direct_message(b, 'game at 6?');                assert r ->> 'status' = 'sent', r::text;
  r := public.send_direct_message(b, 'that was a fucking great rally'); assert r ->> 'status' = 'masked' and r ->> 'text' like '%*******%', r::text;
  assert public.unread_message_count() = 0, 'my own messages are not unread for me';
  r := public.send_direct_message(c, 'hey');                       assert r ->> 'status' = 'not_friends', 'only friends';
  reset role;

  perform pg_temp.as_user(b);
  assert public.unread_message_count() = 2, 'two unread for the recipient';
  r := public.list_conversations();
  assert jsonb_array_length(r) = 1 and (r -> 0 ->> 'unread')::int = 2 and r -> 0 ->> 'display_name' = 'Avery', r::text;
  r := public.list_direct_messages(a);
  assert jsonb_array_length(r) = 2 and r -> 0 ->> 'body' = 'game at 6?' and not (r -> 0 ->> 'is_mine')::boolean, r::text;
  assert public.unread_message_count() = 0, 'opening the chat marks it read';
  mid := (r -> 1 ->> 'id')::uuid;
  r := public.report_direct_message(mid);                         assert r ->> 'status' = 'reported', r::text;
  assert jsonb_array_length(public.list_direct_messages(a)) = 1, 'reported message is hidden for the reporter';
  r := public.send_direct_message(a, 'you r3tard');
  assert r ->> 'status' = 'blocked' and r ->> 'muted_until' is not null, 'slur refused with a mute: ' || r;
  r := public.send_direct_message(a, 'sorry');                     assert r ->> 'status' = 'muted', r::text;
  reset role;

  perform pg_temp.as_user(a);
  assert (select (m ->> 'read')::boolean from jsonb_array_elements(public.list_direct_messages(b)) m limit 1), 'sender sees read receipt';
  assert not exists (select 1 from jsonb_array_elements(public.list_direct_messages(b)) m where m ->> 'body' like '%r3tard%'), 'blocked text never stored';
  perform public.block_user(b);
  assert jsonb_array_length(public.list_direct_messages(b)) = 0 and jsonb_array_length(public.list_conversations()) = 0, 'blocks hide chats';
  r := public.send_direct_message(b, 'hello?');                    assert r ->> 'status' = 'not_friends', 'blocked: no sending';
  reset role;
  perform pg_temp.as_anon(c);
  begin
    perform public.list_conversations();
    assert false, 'anonymous users must not reach messages';
  exception when others then
    assert sqlerrm not like 'anonymous users must%', sqlerrm;
  end;
  reset role;
end $$;

select 'rpc tests passed';
