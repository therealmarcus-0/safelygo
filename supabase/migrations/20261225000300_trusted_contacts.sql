-- SafelyGo migration 3 of 5: trusted contacts.
-- Run AFTER migration 2.
--
-- A row means: "owner_id shares their location with contact_id".
-- It starts as 'pending'. The contact must accept before anything is shared.
--
-- Privacy detail: the person who SENT a request cannot see pending rows. If
-- they could, "a pending row appeared" would tell them the email has an
-- account. This way the app answers the same way for real and unknown emails.

create table public.trusted_contacts (
  id         uuid primary key default gen_random_uuid(),
  owner_id   uuid not null references auth.users (id) on delete cascade,
  contact_id uuid not null references auth.users (id) on delete cascade,
  status     text not null default 'pending' check (status in ('pending', 'accepted')),
  created_at timestamptz not null default now(),
  unique (owner_id, contact_id),
  check (owner_id <> contact_id)
);

create index trusted_contacts_contact_idx on public.trusted_contacts (contact_id);

alter table public.trusted_contacts enable row level security;

revoke all on table public.trusted_contacts from anon, authenticated;
grant select, delete on public.trusted_contacts to authenticated;
grant update (status) on public.trusted_contacts to authenticated;

-- See: requests sent TO you (any status), and your accepted contacts.
create policy "see my contact links" on public.trusted_contacts
  for select to authenticated
  using (
    contact_id = (select auth.uid())
    or (owner_id = (select auth.uid()) and status = 'accepted')
  );

-- Only the invited person can accept, and only pending -> accepted.
create policy "contact accepts request" on public.trusted_contacts
  for update to authenticated
  using (contact_id = (select auth.uid()) and status = 'pending')
  with check (contact_id = (select auth.uid()) and status = 'accepted');

-- Decline (delete a pending request) or remove (delete an accepted link).
create policy "remove contact link" on public.trusted_contacts
  for delete to authenticated
  using (
    contact_id = (select auth.uid())
    or (owner_id = (select auth.uid()) and status = 'accepted')
  );

-- No INSERT right: requests are created by request_trusted_contact() below.

-- Names: you can see the name of someone who sent you a request, and of your
-- accepted contacts. (This policy is added here because it needs the table above.)
create policy "see names of linked people" on public.profiles
  for select to authenticated
  using (
    exists (
      select 1 from public.trusted_contacts tc
      where (tc.contact_id = (select auth.uid()) and tc.owner_id = profiles.id)
         or (tc.owner_id = (select auth.uid()) and tc.contact_id = profiles.id
             and tc.status = 'accepted')
    )
  );

-- Log of lookups, only used for rate limiting. Nobody can read it from the app.
create table public.contact_request_attempts (
  id         bigint generated always as identity primary key,
  user_id    uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now()
);

create index contact_request_attempts_idx on public.contact_request_attempts (user_id, created_at desc);

alter table public.contact_request_attempts enable row level security;
revoke all on table public.contact_request_attempts from anon, authenticated;
-- (RLS on with no policies and no grants = completely closed to the app.)

-- Add a trusted contact by email. The reply is IDENTICAL whether or not the
-- email has an account, so this cannot be used to find out who is a user.
create function public.request_trusted_contact(p_email text)
returns text
language plpgsql security definer
set search_path = ''
as $$
declare
  v_user   uuid := (select auth.uid());
  v_email  text := lower(trim(coalesce(p_email, '')));
  v_target uuid;
begin
  if v_user is null then
    raise exception 'Not signed in' using errcode = '28000';
  end if;
  -- Max 20 lookups per hour, counted for every try (found or not).
  if (select count(*) from public.contact_request_attempts
      where user_id = v_user and created_at > now() - interval '1 hour') >= 20 then
    raise exception 'Too many requests. Please try again later';
  end if;
  insert into public.contact_request_attempts (user_id) values (v_user);

  if char_length(v_email) not between 3 and 254 or position('@' in v_email) = 0 then
    raise exception 'Enter a valid email address';
  end if;

  select id into v_target from auth.users where lower(email) = v_email;

  if v_target is not null and v_target <> v_user then
    insert into public.trusted_contacts (owner_id, contact_id)
    values (v_user, v_target)
    on conflict (owner_id, contact_id) do nothing;
  end if;

  return 'If that email belongs to a SafelyGo account, your request has been sent.';
end;
$$;

revoke all on function public.request_trusted_contact(text) from public, anon;
grant execute on function public.request_trusted_contact(text) to authenticated;
