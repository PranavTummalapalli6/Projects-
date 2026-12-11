-- New KPI event names for friend messages, court chat shortcuts and the weather view.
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
                     'post_blocked', 'post_reported', 'user_blocked', 'health_linked', 'nearby_players_shown',
                     -- added with friend messages, court chat shortcuts and the weather view
                     'weather_opened', 'chat_opened', 'dm_sent', 'dm_masked', 'dm_blocked', 'dm_reported') then
    return;
  end if;
  if octet_length(coalesce(p_props, '{}'::jsonb)::text) > 1024 then p_props := '{}'::jsonb; end if;
  insert into private.analytics_events (event, facility_id, props) values (p_event, p_facility_id, coalesce(p_props, '{}'::jsonb));
end $$;
