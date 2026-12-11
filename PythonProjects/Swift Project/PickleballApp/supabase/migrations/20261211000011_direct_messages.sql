-- Friend-to-friend messages. Same automatic rules as court boards (no manual moderation):
-- friends only, blocks respected, profanity masked, slurs refused with a 1-hour mute, rate limited;
-- reporting a message hides it for the reporter. Tables are reachable only through the RPCs below.

create table if not exists public.direct_messages (
  id uuid primary key default gen_random_uuid(),
  sender uuid not null references auth.users (id) on delete cascade,
  recipient uuid not null references auth.users (id) on delete cascade,
  body text not null check (char_length(body) between 1 and 500),
  created_at timestamptz not null default now(),
  read_at timestamptz,
  hidden_for_recipient boolean not null default false,
  check (sender <> recipient)
);
create index if not exists direct_messages_pair
  on public.direct_messages (least(sender, recipient), greatest(sender, recipient), created_at desc);
create index if not exists direct_messages_unread on public.direct_messages (recipient) where read_at is null;

create table if not exists public.dm_reports (
  message_id uuid not null references public.direct_messages (id) on delete cascade,
  reporter uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (message_id, reporter)
);

alter table public.direct_messages enable row level security;
alter table public.dm_reports enable row level security;
revoke all on public.direct_messages, public.dm_reports from anon, authenticated;

create or replace function public.send_direct_message(p_to uuid, p_body text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_account(); v_until timestamptz; m jsonb; v_id uuid; v_at timestamptz;
        v_body text := trim(coalesce(p_body, ''));
begin
  select muted_until into v_until from public.chat_mutes where user_id = v_uid and muted_until > now();
  if v_until is not null then return jsonb_build_object('status', 'muted', 'muted_until', v_until); end if;
  if char_length(v_body) = 0 or char_length(v_body) > 500 then return jsonb_build_object('status', 'invalid_length'); end if;
  if (select display_name from public.profiles where id = v_uid) is null then return jsonb_build_object('status', 'name_required'); end if;
  -- Same answer for "not friends" and "blocked" so a block isn't revealed.
  if p_to is null or not private.are_friends(v_uid, p_to) or private.is_blocked_between(v_uid, p_to) then
    return jsonb_build_object('status', 'not_friends');
  end if;
  if (select count(*) from public.direct_messages where sender = v_uid and created_at > now() - interval '1 minute') >= 10 then
    return jsonb_build_object('status', 'rate_limited');
  end if;
  m := private.moderate_text(v_body);
  if m ->> 'action' = 'blocked' then
    insert into public.chat_mutes (user_id, muted_until) values (v_uid, now() + interval '1 hour')
    on conflict (user_id) do update set muted_until = now() + interval '1 hour', strikes = public.chat_mutes.strikes + 1
    returning muted_until into v_until;
    return jsonb_build_object('status', 'blocked', 'muted_until', v_until);
  end if;
  insert into public.direct_messages (sender, recipient, body) values (v_uid, p_to, m ->> 'text')
  returning id, created_at into v_id, v_at;
  return jsonb_build_object('status', case when m ->> 'action' = 'masked' then 'masked' else 'sent' end,
                            'message_id', v_id, 'text', m ->> 'text', 'created_at', v_at);
end $$;

-- One row per current friend you've exchanged messages with, newest first.
create or replace function public.list_conversations() returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_account();
begin
  return coalesce((
    with mine as (
      select dm.*, case when dm.sender = v_uid then dm.recipient else dm.sender end as other
      from public.direct_messages dm
      where (dm.sender = v_uid or dm.recipient = v_uid)
        and not (dm.recipient = v_uid and dm.hidden_for_recipient)
    ), latest as (
      select distinct on (other) other, body, created_at, sender = v_uid as from_me
      from mine order by other, created_at desc
    )
    select jsonb_agg(jsonb_build_object(
             'friend_id', l.other, 'display_name', coalesce(p.display_name, 'Player'),
             'last_body', l.body, 'last_at', l.created_at, 'last_from_me', l.from_me,
             'unread', (select count(*) from mine u where u.other = l.other and u.recipient = v_uid and u.read_at is null))
           order by l.created_at desc)
    from latest l join public.profiles p on p.id = l.other
    where private.are_friends(v_uid, l.other) and not private.is_blocked_between(v_uid, l.other)
  ), '[]'::jsonb);
end $$;

-- The latest messages with one friend (oldest first, for display), and marks theirs as read.
create or replace function public.list_direct_messages(p_friend uuid, p_limit int default 60) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_account();
begin
  if p_friend is null or not private.are_friends(v_uid, p_friend) or private.is_blocked_between(v_uid, p_friend) then
    return '[]'::jsonb;
  end if;
  update public.direct_messages set read_at = now()
  where recipient = v_uid and sender = p_friend and read_at is null;
  return coalesce((
    select jsonb_agg(jsonb_build_object('id', x.id, 'body', x.body, 'created_at', x.created_at,
                                        'is_mine', x.sender = v_uid, 'read', x.read_at is not null)
                     order by x.created_at asc)
    from (
      select * from public.direct_messages dm
      where ((dm.sender = v_uid and dm.recipient = p_friend) or (dm.sender = p_friend and dm.recipient = v_uid))
        and not (dm.recipient = v_uid and dm.hidden_for_recipient)
      order by dm.created_at desc
      limit least(greatest(coalesce(p_limit, 60), 1), 200)
    ) x
  ), '[]'::jsonb);
end $$;

create or replace function public.unread_message_count() returns int
language sql stable security definer set search_path = public, extensions, pg_temp as $$
  select count(*)::int from public.direct_messages dm
  where dm.recipient = private.require_account() and dm.read_at is null and not dm.hidden_for_recipient
    and private.are_friends(dm.recipient, dm.sender) and not private.is_blocked_between(dm.recipient, dm.sender)
$$;

-- Only the recipient can report; the message disappears for them straight away.
create or replace function public.report_direct_message(p_message_id uuid) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_account();
begin
  if not exists (select 1 from public.direct_messages where id = p_message_id and recipient = v_uid) then
    return jsonb_build_object('status', 'not_found');
  end if;
  insert into public.dm_reports (message_id, reporter) values (p_message_id, v_uid) on conflict do nothing;
  update public.direct_messages set hidden_for_recipient = true where id = p_message_id;
  return jsonb_build_object('status', 'reported', 'hidden', true);
end $$;

do $$
declare f text;
begin
  foreach f in array array[
    'public.send_direct_message(uuid, text)', 'public.list_conversations()', 'public.list_direct_messages(uuid, int)',
    'public.unread_message_count()', 'public.report_direct_message(uuid)']
  loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
