-- SafelyGo migration 4 of 5: location sharing, push tokens, cleanup, realtime.
-- Run AFTER migration 3.
--
-- Location sharing rules enforced HERE, in the database:
--  * Off by default: no row = not sharing.
--  * Positions are map x/y (0 to 1), never real GPS coordinates.
--  * Only the owner and their ACCEPTED contacts can read it, and only until
--    expires_at. The expiry is checked with now() on every read, so an expired
--    share is invisible even if the phone is off or the app was closed.
--  * The timer is set by the SERVER clock and is capped at 2 hours.
--  * Stop = the row is deleted. Nothing is kept as history.

-- The primary key is a random id on purpose. Supabase Realtime sends the
-- primary key of a deleted row to EVERY subscriber (it cannot apply RLS to
-- deletes). If the key were the owner's user id, every student would learn who
-- just stopped sharing. A random id reveals nothing.
create table public.location_shares (
  id           uuid primary key default gen_random_uuid(),
  owner_id     uuid not null unique references auth.users (id) on delete cascade,
  x            double precision not null check (x between 0 and 1),
  y            double precision not null check (y between 0 and 1),
  mode         text not null check (mode in ('live', 'demo')),
  until_arrive boolean not null default false,
  started_at   timestamptz not null default now(),
  expires_at   timestamptz not null,
  updated_at   timestamptz not null default now(),
  check (expires_at > started_at and expires_at <= started_at + interval '2 hours')
);

alter table public.location_shares enable row level security;

revoke all on table public.location_shares from anon, authenticated;
grant select, delete on public.location_shares to authenticated;
-- While sharing, the app can move the pin (x, y) but cannot touch the timer.
grant update (x, y) on public.location_shares to authenticated;

create policy "owner or accepted contact reads share" on public.location_shares
  for select to authenticated
  using (
    owner_id = (select auth.uid())
    or (
      expires_at > now()
      and exists (
        select 1 from public.trusted_contacts tc
        where tc.owner_id = location_shares.owner_id
          and tc.contact_id = (select auth.uid())
          and tc.status = 'accepted'
      )
    )
  );

-- Move your pin. Not allowed once the share has expired.
create policy "owner moves own pin" on public.location_shares
  for update to authenticated
  using (owner_id = (select auth.uid()) and expires_at > now())
  with check (owner_id = (select auth.uid()));

-- Stop sharing.
create policy "owner stops sharing" on public.location_shares
  for delete to authenticated
  using (owner_id = (select auth.uid()));

-- No INSERT right: sharing starts through start_location_sharing() below.

create function public.touch_location_share()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

revoke all on function public.touch_location_share() from public, anon, authenticated;

create trigger location_shares_touch
  before update on public.location_shares
  for each row execute function public.touch_location_share();

-- Start sharing. The app sends a number of minutes (1 to 120), NOT a clock
-- time, so the end time always comes from the server's clock.
-- Starting again replaces your old share. Never log or RAISE the x/y values.
create function public.start_location_sharing(
  p_minutes      integer,
  p_x            double precision,
  p_y            double precision,
  p_mode         text,
  p_until_arrive boolean default false
)
returns timestamptz
language plpgsql security definer
set search_path = ''
as $$
declare
  v_user    uuid := (select auth.uid());
  v_expires timestamptz;
begin
  if v_user is null then
    raise exception 'Not signed in' using errcode = '28000';
  end if;
  if p_minutes is null or p_minutes < 1 or p_minutes > 120 then
    raise exception 'Sharing time must be between 1 and 120 minutes';
  end if;
  if p_mode is null or p_mode not in ('live', 'demo') then
    raise exception 'Invalid mode';
  end if;
  -- Checked here so a bad value never ends up inside an error message.
  if p_x is null or p_y is null or p_x not between 0 and 1 or p_y not between 0 and 1 then
    raise exception 'Position must be on the map';
  end if;

  delete from public.location_shares where owner_id = v_user;

  insert into public.location_shares (owner_id, x, y, mode, until_arrive, started_at, expires_at)
  values (v_user, p_x, p_y, p_mode, coalesce(p_until_arrive, false),
          now(), now() + make_interval(mins => p_minutes))
  returning expires_at into v_expires;

  return v_expires;
end;
$$;

revoke all on function public.start_location_sharing(integer, double precision, double precision, text, boolean)
  from public, anon;
grant execute on function public.start_location_sharing(integer, double precision, double precision, text, boolean)
  to authenticated;

-- ----------------------------------------------------------- device_tokens
-- Push notification addresses (Firebase). Each phone has one token. If a
-- different person signs in on the same phone, the token moves to them.
create table public.device_tokens (
  token      text primary key,
  user_id    uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index device_tokens_user_idx on public.device_tokens (user_id);

alter table public.device_tokens enable row level security;

revoke all on table public.device_tokens from anon, authenticated;
grant select, delete on public.device_tokens to authenticated;

create policy "own tokens" on public.device_tokens
  for select to authenticated
  using (user_id = (select auth.uid()));

create policy "delete own tokens" on public.device_tokens
  for delete to authenticated
  using (user_id = (select auth.uid()));

create function public.register_device_token(p_token text)
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  v_user uuid := (select auth.uid());
begin
  if v_user is null then
    raise exception 'Not signed in' using errcode = '28000';
  end if;
  if p_token is null or char_length(p_token) not between 10 and 4096 then
    raise exception 'Invalid token';
  end if;
  insert into public.device_tokens (token, user_id)
  values (p_token, v_user)
  on conflict (token) do update set user_id = excluded.user_id, updated_at = now();
end;
$$;

revoke all on function public.register_device_token(text) from public, anon;
grant execute on function public.register_device_token(text) to authenticated;

-- ------------------------------------------------- cleanup of expired data
-- Every 5 minutes: delete expired shares for good, and old rate-limit rows.
-- (pg_cron ships with Supabase. If it is missing, this block does nothing and
-- you can enable it under Database > Extensions, then re-run just this block.)
do $$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    create extension if not exists pg_cron;
    perform cron.schedule(
      'safelygo-cleanup',
      '*/5 * * * *',
      $job$
        delete from public.location_shares where expires_at < now();
        delete from public.contact_request_attempts where created_at < now() - interval '1 day';
      $job$
    );
  else
    raise notice 'pg_cron is not available: enable it in Database > Extensions, then re-run this block';
  end if;
end;
$$;

-- --------------------------------------------------------------- realtime
-- Lets the app get live updates (new reports, status changes, moving pins).
-- Realtime still obeys the RLS policies above.
do $$
declare
  t text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach t in array array['reports', 'trusted_contacts', 'location_shares'] loop
      if not exists (
        select 1 from pg_publication_tables
        where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t
      ) then
        execute format('alter publication supabase_realtime add table public.%I', t);
      end if;
    end loop;
  end if;
end;
$$;
