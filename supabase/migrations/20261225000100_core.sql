-- SafelyGo migration 1 of 5: profiles, places, emergency contacts.
-- Paste this whole file into the Supabase SQL editor and press Run.
--
-- Rules used in every migration:
--  * Row Level Security (RLS) is turned on in the same file that creates the table.
--  * Supabase gives the anon/authenticated roles broad table rights by default,
--    so each table starts with REVOKE ALL and then grants back only what the
--    app needs. Nobody gets more than they need.
--  * "anon" (not signed in) gets nothing at all. The app requires login.

-- ---------------------------------------------------------------- profiles
-- One row per signed-up user. Created automatically by a trigger (below).
create table public.profiles (
  id         uuid primary key references auth.users (id) on delete cascade,
  full_name  text not null default '' check (char_length(full_name) <= 80),
  role       text not null default 'student' check (role in ('student', 'staff')),
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

revoke all on table public.profiles from anon, authenticated;
grant select on public.profiles to authenticated;
-- Column-level grant: a user may change ONLY full_name. Not role, not id.
grant update (full_name) on public.profiles to authenticated;

-- Staff check used by many policies. SECURITY DEFINER means it runs with the
-- table owner's rights, so it can read profiles without triggering the
-- profiles policies again (which would loop forever).
create function public.is_staff()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles
    where id = (select auth.uid()) and role = 'staff'
  );
$$;

revoke all on function public.is_staff() from public, anon;
grant execute on function public.is_staff() to authenticated;

create policy "read own profile" on public.profiles
  for select to authenticated
  using (id = (select auth.uid()));

create policy "staff read all profiles" on public.profiles
  for select to authenticated
  using ((select public.is_staff()));

create policy "update own profile" on public.profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- Everyone who signs up becomes a student. Whatever the app sends as
-- "role" is ignored: only full_name is copied from the sign-up data.
create function public.handle_new_user()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, full_name, role)
  values (
    new.id,
    left(trim(coalesce(new.raw_user_meta_data ->> 'full_name', '')), 80),
    'student'
  );
  return new;
end;
$$;

revoke all on function public.handle_new_user() from public, anon, authenticated;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Second lock on the role column (the first lock is the column grant above).
-- If anyone using the app's login roles ever manages to change a role, this
-- stops it. The dashboard and SQL editor use other roles, so YOU can still
-- promote someone to staff.
create function public.block_role_change()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.role is distinct from old.role
     and current_user in ('anon', 'authenticated') then
    raise exception 'Roles can only be changed from the Supabase dashboard';
  end if;
  return new;
end;
$$;

revoke all on function public.block_role_change() from public, anon, authenticated;

create trigger profiles_block_role_change
  before update on public.profiles
  for each row execute function public.block_role_change();

-- ------------------------------------------------------------------ places
-- Buildings and safety spots on the campus map. x and y are positions on the
-- drawing from 0 to 1 (0,0 = top-left). They are NOT real GPS coordinates.
-- The id is a short readable name like 'library' so the map code can use it.
create table public.places (
  id          text primary key check (id ~ '^[a-z0-9_]+$'),
  name        text not null,
  kind        text not null check (kind in ('building', 'safety_spot')),
  x           double precision not null check (x between 0 and 1),
  y           double precision not null check (y between 0 and 1),
  description text not null default ''
);

alter table public.places enable row level security;

revoke all on table public.places from anon, authenticated;
grant select on public.places to authenticated;

create policy "signed-in users read places" on public.places
  for select to authenticated
  using (true);

-- ------------------------------------------------------ emergency_contacts
-- All numbers are fake. The CHECK only allows 555-0100 to 555-0199, a range
-- reserved for fiction, so a real number (like 911) cannot be stored at all.
create table public.emergency_contacts (
  id          bigint generated always as identity primary key,
  name        text not null,
  description text not null default '',
  phone       text not null check (phone ~ '^555-01[0-9]{2}$'),
  sort_order  integer not null default 0
);

alter table public.emergency_contacts enable row level security;

revoke all on table public.emergency_contacts from anon, authenticated;
grant select on public.emergency_contacts to authenticated;

create policy "signed-in users read emergency contacts" on public.emergency_contacts
  for select to authenticated
  using (true);
