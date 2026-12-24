-- SafelyGo migration 2 of 5: reports, private report details, report photos.
-- Run AFTER migration 1.
--
-- A report is stored in TWO tables on purpose:
--   reports         = the public half  (category, building, status)
--   report_details  = the private half (who sent it, description, time, photo)
-- RLS works on whole rows, so students are allowed to read reports but are
-- NOT allowed to read report_details. That is how the database itself hides
-- who submitted a report.

-- ----------------------------------------------------------------- reports
create table public.reports (
  id         uuid primary key default gen_random_uuid(),
  category   text not null check (category in (
               'suspicious_activity', 'theft', 'harassment', 'safety_hazard',
               'medical', 'vandalism', 'fire_smoke', 'other')),
  place_id   text not null references public.places (id),
  status     text not null default 'new' check (status in ('new', 'in_progress', 'resolved')),
  created_at timestamptz not null default now()
);

create index reports_status_created_idx on public.reports (status, created_at desc);

alter table public.reports enable row level security;

revoke all on table public.reports from anon, authenticated;
grant select on public.reports to authenticated;
-- Only the status column can ever be updated, and only by staff (policy below).
grant update (status) on public.reports to authenticated;

create policy "signed-in users read reports" on public.reports
  for select to authenticated
  using (true);

create policy "staff change report status" on public.reports
  for update to authenticated
  using ((select public.is_staff()))
  with check ((select public.is_staff()));

-- No INSERT or DELETE rights: new reports go through submit_report() below.

-- ---------------------------------------------------------- report_details
create table public.report_details (
  report_id   uuid primary key references public.reports (id) on delete cascade,
  reporter_id uuid references auth.users (id) on delete set null,
  description text not null check (char_length(description) between 1 and 500),
  occurred_at timestamptz not null,
  photo_path  text,
  created_at  timestamptz not null default now()
);

create index report_details_reporter_idx on public.report_details (reporter_id, created_at desc);

alter table public.report_details enable row level security;

revoke all on table public.report_details from anon, authenticated;
grant select on public.report_details to authenticated;

-- Only the person who sent it, and staff. Nobody else.
create policy "reporter or staff read details" on public.report_details
  for select to authenticated
  using (reporter_id = (select auth.uid()) or (select public.is_staff()));

-- ----------------------------------------------------------- submit_report
-- The ONLY way to create a report. It writes both halves together and checks
-- everything on the server, so a modified app cannot skip the rules.
-- The app makes the report id itself (so the photo can be uploaded first to
-- <your user id>/<report id>) and passes p_has_photo = true if it uploaded one.
create function public.submit_report(
  p_report_id   uuid,
  p_category    text,
  p_place_id    text,
  p_description text,
  p_occurred_at timestamptz default null,
  p_has_photo   boolean default false
)
returns uuid
language plpgsql security definer
set search_path = ''
as $$
declare
  v_user uuid := (select auth.uid());
  v_desc text := trim(coalesce(p_description, ''));
  v_path text;
begin
  if v_user is null then
    raise exception 'Not signed in' using errcode = '28000';
  end if;
  if p_report_id is null then
    raise exception 'Missing report id';
  end if;
  if char_length(v_desc) not between 1 and 500 then
    raise exception 'Description must be 1 to 500 characters';
  end if;
  if not exists (select 1 from public.places where id = p_place_id and kind = 'building') then
    raise exception 'Pick a building from the list';
  end if;
  if p_occurred_at is not null and p_occurred_at > now() + interval '5 minutes' then
    raise exception 'The time cannot be in the future';
  end if;
  -- Spam guard: at most 10 reports per hour per person.
  if (select count(*) from public.report_details
      where reporter_id = v_user and created_at > now() - interval '1 hour') >= 10 then
    raise exception 'Too many reports. Please try again later';
  end if;

  if p_has_photo then
    v_path := v_user::text || '/' || p_report_id::text;
    if not exists (select 1 from storage.objects
                   where bucket_id = 'report-photos' and name = v_path) then
      raise exception 'The photo was not uploaded';
    end if;
  end if;

  insert into public.reports (id, category, place_id)
  values (p_report_id, p_category, p_place_id);

  insert into public.report_details (report_id, reporter_id, description, occurred_at, photo_path)
  values (p_report_id, v_user, v_desc, coalesce(p_occurred_at, now()), v_path);

  return p_report_id;
end;
$$;

revoke all on function public.submit_report(uuid, text, text, text, timestamptz, boolean)
  from public, anon;
grant execute on function public.submit_report(uuid, text, text, text, timestamptz, boolean)
  to authenticated;

-- ------------------------------------------------------------ photo bucket
-- Private bucket: no public links. Photos live at <user id>/<report id>.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('report-photos', 'report-photos', false, 5242880, array['image/jpeg', 'image/png'])
on conflict (id) do update
  set public = false,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

create policy "report photos: upload to own folder" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'report-photos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

create policy "report photos: owner or staff can view" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'report-photos'
    and ((storage.foldername(name))[1] = (select auth.uid())::text
         or (select public.is_staff()))
  );

-- You can only delete a photo that is NOT attached to a sent report. That
-- cleans up a failed upload, but stops anyone removing evidence afterwards.
create policy "report photos: owner can delete unattached" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'report-photos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and not exists (
      select 1 from public.report_details d where d.photo_path = storage.objects.name
    )
  );
