-- LOCAL TESTING ONLY. Run with supabase/tests/run_local_tests.sh
-- Acts as different people (alice, bob, carol...) and checks the database
-- security rules from CLAUDE.md. Any failed check stops the run with "FAIL".
-- Everything here is invented test data.

\set ON_ERROR_STOP on
\set VERBOSITY terse
\pset tuples_only on

-- ------------------------------------------------------------ test helpers
create schema test;
grant usage on schema test to anon, authenticated;

create function test.expect(cond boolean, msg text) returns void language plpgsql as $$
begin
  if cond is not true then raise exception 'FAIL: %', msg; end if;
  raise notice 'ok   - %', msg;
end $$;

-- Runs a statement as the CURRENT role. It must raise an error, and (optionally)
-- the error text must contain a fragment, so we know the RIGHT thing blocked it.
create function test.must_fail(stmt text, msg text, fragment text default null) returns void language plpgsql as $$
begin
  begin
    execute stmt;
  exception when others then
    if fragment is not null and sqlerrm not ilike '%' || fragment || '%' then
      raise exception 'FAIL: % (blocked for the wrong reason: %)', msg, sqlerrm;
    end if;
    raise notice 'ok   - % [blocked: %]', msg, sqlerrm;
    return;
  end;
  raise exception 'FAIL: % (this was allowed but must be blocked)', msg;
end $$;

-- How many rows an INSERT/UPDATE/DELETE touched (RLS hides rows, it does not error).
create function test.rows_changed(stmt text) returns bigint language plpgsql as $$
declare n bigint;
begin
  execute stmt;
  get diagnostics n = row_count;
  return n;
end $$;

-- How many rows a SELECT can see.
create function test.n(stmt text) returns bigint language plpgsql as $$
declare n bigint;
begin
  execute 'select count(*) from (' || stmt || ') q' into n;
  return n;
end $$;

-- ------------------------------------------------------------ test people
\set alice   a0000000-0000-0000-0000-000000000001
\set bob     a0000000-0000-0000-0000-000000000002
\set carol   a0000000-0000-0000-0000-000000000003
\set dave    a0000000-0000-0000-0000-000000000004
\set erin    a0000000-0000-0000-0000-000000000005
\set mallory a0000000-0000-0000-0000-000000000006
\set frank   a0000000-0000-0000-0000-000000000007
\set r1 c0000000-0000-0000-0000-000000000001
\set r2 c0000000-0000-0000-0000-000000000002
\set r3 c0000000-0000-0000-0000-000000000003
\set r4 c0000000-0000-0000-0000-000000000004

insert into auth.users (id, email, raw_user_meta_data) values
  (:'alice',   'alice@example.test',   '{"full_name": "Alice Adams"}'),
  (:'bob',     'Bob@Example.test',     '{"full_name": "Bob Brown"}'),
  (:'carol',   'carol@example.test',   '{"full_name": "Carol Cruz"}'),
  (:'dave',    'dave@example.test',    '{"full_name": "Dave Diaz"}'),
  (:'erin',    'erin@example.test',    '{"full_name": "Erin Estes"}'),
  (:'mallory', 'mallory@example.test', '{"full_name": "Mallory", "role": "staff"}'),
  (:'frank',   'frank@example.test',   '{"full_name": "Frank Fox"}');

-- Marcus makes staff from the dashboard; here the superuser plays that part.
update public.profiles set role = 'staff' where id = :'carol';

\echo
\echo === A. Profiles and roles ===
select test.expect((select role from public.profiles where id = :'mallory') = 'student',
  'sign-up ignores a role sent in the sign-up data');
select test.expect((select full_name from public.profiles where id = :'alice') = 'Alice Adams',
  'sign-up copies the name');
select test.expect((select role from public.profiles where id = :'carol') = 'staff',
  'the owner can make someone staff from the dashboard');

set role authenticated;
set request.jwt.claim.sub to :'alice';
select test.expect(test.n('select * from public.profiles') = 1, 'a student sees only their own profile');
select test.must_fail('update public.profiles set role = ''staff'' where id = auth.uid()',
  'a student cannot make themselves staff', 'permission denied');
select test.expect(test.rows_changed('update public.profiles set full_name = ''Alice A'' where id = auth.uid()') = 1,
  'a student can change their own name');
select test.expect(test.rows_changed('update public.profiles set full_name = ''Hacked'' where id <> auth.uid()') = 0,
  'a student cannot change someone else''s name');
select test.must_fail('insert into public.profiles (id) values (gen_random_uuid())',
  'a student cannot insert profiles', 'permission denied');
select test.must_fail('delete from public.profiles where id = auth.uid()',
  'a student cannot delete profiles', 'permission denied');
reset role;

-- Second lock: even if the column grant were ever added by mistake, the trigger stops it.
grant update (role) on public.profiles to authenticated;
set role authenticated;
set request.jwt.claim.sub to :'alice';
select test.must_fail('update public.profiles set role = ''staff'' where id = auth.uid()',
  'the role trigger blocks a role change even with the column grant', 'dashboard');
reset role;
revoke update (role) on public.profiles from authenticated;

set role authenticated;
set request.jwt.claim.sub to :'carol';
select test.expect(test.n('select * from public.profiles') = 7, 'staff can read every profile');
reset role;

\echo
\echo === B. Places and emergency contacts ===
set role authenticated;
set request.jwt.claim.sub to :'alice';
select test.expect(test.n('select * from public.places') = 8, 'students can read places');
select test.expect(test.n('select * from public.emergency_contacts') = 6, 'students can read emergency contacts');
select test.must_fail('insert into public.places (id,name,kind,x,y) values (''x'',''x'',''building'',0,0)',
  'students cannot add places', 'permission denied');
select test.must_fail('update public.emergency_contacts set phone = ''555-0199''',
  'students cannot edit emergency contacts', 'permission denied');
reset role;
select test.must_fail($$insert into public.emergency_contacts (name, phone) values ('Real', '911')$$,
  'the table refuses 911', 'check');
select test.must_fail($$insert into public.emergency_contacts (name, phone) values ('Real', '555-0200')$$,
  'the table refuses numbers outside 555-0100..0199', 'check');
select test.must_fail($$insert into public.emergency_contacts (name, phone) values ('Real', '212-555-0123')$$,
  'the table refuses a real-looking number', 'check');

\echo
\echo === C. Reports: the submitter stays hidden ===
set role authenticated;
set request.jwt.claim.sub to :'alice';
select test.expect(public.submit_report(:'r1', 'theft', 'library', '  Bike stolen from the rack  ', null, false) = :'r1'::uuid,
  'alice submits a report');
select test.expect((select description from public.report_details where report_id = :'r1') = 'Bike stolen from the rack',
  'description is trimmed');
select test.expect(test.n('select * from public.report_details') = 1, 'alice can read her own details');
reset role;

set role authenticated;
set request.jwt.claim.sub to :'bob';
select test.expect(test.n('select * from public.reports') = 1, 'bob can see the report (category, building, status)');
select test.expect((select place_id from public.reports) = 'library', 'bob sees the building');
select test.expect(test.n('select * from public.report_details') = 0, 'bob CANNOT see description or who sent it');
select test.expect(test.n('select reporter_id from public.report_details') = 0, 'bob cannot read reporter_id');
select test.must_fail($$insert into public.reports (category, place_id) values ('theft','library')$$,
  'bob cannot insert a report directly', 'permission denied');
select test.must_fail($$insert into public.report_details (report_id, description, occurred_at) values (gen_random_uuid(),'x',now())$$,
  'bob cannot insert details directly', 'permission denied');
select test.expect(test.rows_changed('update public.reports set status = ''resolved''') = 0, 'a student cannot change a status');
select test.must_fail('update public.reports set category = ''other''', 'a student cannot change a category', 'permission denied');
select test.must_fail('delete from public.reports', 'a student cannot delete a report', 'permission denied');
reset role;

set role authenticated;
set request.jwt.claim.sub to :'alice';
select test.expect(test.rows_changed('update public.reports set status = ''resolved''') = 0, 'the reporter cannot change the status either');
reset role;

set role authenticated;
set request.jwt.claim.sub to :'carol';
select test.expect(test.n('select * from public.report_details') = 1, 'staff can read the private details');
select test.expect((select reporter_id from public.report_details) = :'alice'::uuid, 'staff can see who sent it');
select test.expect(test.rows_changed($$update public.reports set status = 'in_progress'$$) = 1, 'staff can move a report to In Progress');
select test.expect((select status from public.reports) = 'in_progress', 'status really changed');
select test.must_fail('update public.reports set category = ''other''', 'staff can change ONLY the status column', 'permission denied');
reset role;

\echo
\echo === C2. submit_report checks ===
set role authenticated;
set request.jwt.claim.sub to :'alice';
select test.must_fail($$select public.submit_report(gen_random_uuid(),'theft','library','','2020-01-01',false)$$, 'empty description', 'Description');
select test.must_fail($$select public.submit_report(gen_random_uuid(),'theft','library','    ',null,false)$$, 'blank description', 'Description');
select test.must_fail($$select public.submit_report(gen_random_uuid(),'theft','library',repeat('a',501),null,false)$$, '501 characters', 'Description');
select test.expect(public.submit_report(gen_random_uuid(),'other','chapel',repeat('a',500),null,false) is not null, 'exactly 500 characters is fine');
select test.must_fail($$select public.submit_report(gen_random_uuid(),'theft','safety_office','x',null,false)$$, 'a safety spot is not a building', 'building');
select test.must_fail($$select public.submit_report(gen_random_uuid(),'theft','nowhere','x',null,false)$$, 'unknown building', 'building');
select test.must_fail($$select public.submit_report(gen_random_uuid(),'bad_category','library','x',null,false)$$, 'unknown category', 'check');
select test.must_fail($$select public.submit_report(gen_random_uuid(),'theft','library','x', now() + interval '1 day', false)$$, 'time in the future', 'future');
select test.must_fail($$select public.submit_report(gen_random_uuid(),'theft','library','x',null,true)$$, 'photo claimed but never uploaded', 'photo');
select test.must_fail($$select public.submit_report('c0000000-0000-0000-0000-000000000001','theft','library','x',null,false)$$, 'reusing a report id', 'duplicate');
reset role;

set role authenticated;
set request.jwt.claim.sub to '';
select test.must_fail($$select public.submit_report(gen_random_uuid(),'theft','library','x',null,false)$$, 'no signed-in user', 'Not signed in');
reset role;

set role anon;
select test.must_fail($$select public.submit_report(gen_random_uuid(),'theft','library','x',null,false)$$, 'anon cannot call submit_report', 'permission denied');
reset role;

-- Spam guard: erin may send 10 per hour, the 11th is refused.
set role authenticated;
set request.jwt.claim.sub to :'erin';
select public.submit_report(gen_random_uuid(),'other','chapel','spam ' || g,null,false) from generate_series(1,10) g;
select test.must_fail($$select public.submit_report(gen_random_uuid(),'other','chapel','spam 11',null,false)$$, 'the 11th report in an hour', 'Too many');
reset role;

\echo
\echo === C3. Report photos ===
-- Pretend the app uploaded files (the superuser stands in for the storage API).
insert into storage.objects (bucket_id, name) values
  ('report-photos', :'alice' || '/' || :'r2'),
  ('report-photos', :'bob'   || '/' || :'r4');

select test.expect((select public from storage.buckets where id = 'report-photos') = false, 'the photo bucket is private');
select test.expect((select file_size_limit from storage.buckets where id = 'report-photos') = 5242880, 'photo limit is 5 MB');

set role authenticated;
set request.jwt.claim.sub to :'alice';
select test.expect(public.submit_report(:'r2', 'vandalism', 'dorms', 'Graffiti on the wall', null, true) = :'r2'::uuid, 'report with a photo');
select test.expect((select photo_path from public.report_details where report_id = :'r2') = :'alice' || '/' || :'r2', 'photo path is <user>/<report>');
select test.must_fail($$select public.submit_report('c0000000-0000-0000-0000-000000000004','vandalism','dorms','Trying to claim bob''s photo',null,true)$$,
  'alice cannot attach bob''s photo to her report', 'photo');
select test.expect(test.n('select * from storage.objects') = 1, 'alice sees only her own photo');
select test.must_fail($$insert into storage.objects (bucket_id, name) values ('report-photos', 'a0000000-0000-0000-0000-000000000002/sneaky')$$,
  'alice cannot upload into bob''s folder', 'row-level security');
reset role;

set role authenticated;
set request.jwt.claim.sub to :'bob';
select test.expect(test.n('select * from storage.objects') = 1, 'bob sees only his own photo, not alice''s');
select test.expect(test.rows_changed($$delete from storage.objects where name like 'a0000000-0000-0000-0000-000000000001/%'$$) = 0, 'bob cannot delete alice''s photo');
select test.expect(test.rows_changed($$insert into storage.objects (bucket_id, name) values ('report-photos', 'a0000000-0000-0000-0000-000000000002/mine')$$) = 1, 'bob can upload into his own folder');
reset role;

set role authenticated;
set request.jwt.claim.sub to :'carol';
select test.expect(test.n('select * from storage.objects') = 3, 'staff can see every photo');
reset role;

-- Evidence cannot be deleted once attached to a report, but a stray upload can.
insert into storage.objects (bucket_id, name) values ('report-photos', :'alice' || '/stray-upload');
set role authenticated;
set request.jwt.claim.sub to :'alice';
select test.expect(test.rows_changed($$delete from storage.objects where name like '%/c0000000-0000-0000-0000-000000000002'$$) = 0,
  'alice cannot delete the photo of a report she sent (evidence)');
select test.expect(test.rows_changed($$delete from storage.objects where name like '%/stray-upload'$$) = 1,
  'alice can delete an upload that never became a report');
reset role;

select test.expect(not exists (
    select 1 from pg_constraint c
    where c.conrelid = 'public.location_shares'::regclass and c.contype = 'p'
      and pg_get_constraintdef(c.oid) ilike '%owner_id%'),
  'location_shares primary key is a random id, not the user id (Realtime sends it on delete)');

\echo
\echo === D. Trusted contacts ===
set role authenticated;
set request.jwt.claim.sub to :'alice';
select public.request_trusted_contact('  BOB@example.TEST ') as m_real \gset
select public.request_trusted_contact('nobody@example.test') as m_fake \gset
select public.request_trusted_contact('alice@example.test') as m_self \gset
select test.expect(:'m_real' = :'m_fake' and :'m_fake' = :'m_self', 'same reply for a real, an unknown, and your own email');
select test.expect(test.n('select * from public.trusted_contacts') = 0, 'the sender cannot see the pending request (no way to learn the email exists)');
select test.must_fail($$select public.request_trusted_contact('not-an-email')$$, 'badly formed email', 'valid email');
select test.must_fail($$insert into public.trusted_contacts (owner_id, contact_id) values (auth.uid(), 'a0000000-0000-0000-0000-000000000004')$$,
  'no direct insert into trusted_contacts', 'permission denied');
select test.expect(test.rows_changed($$update public.trusted_contacts set status = 'accepted'$$) = 0, 'the sender cannot accept their own request');
reset role;

select test.expect((select count(*) from public.trusted_contacts) = 1, 'exactly one request exists (unknown email and self created nothing)');
select test.expect((select status from public.trusted_contacts) = 'pending', 'it starts as pending');

set role authenticated;
set request.jwt.claim.sub to :'alice';
select public.request_trusted_contact('bob@example.test') as m_again \gset
reset role;
select test.expect((select count(*) from public.trusted_contacts) = 1, 'asking twice does not create a duplicate');

set role authenticated;
set request.jwt.claim.sub to :'dave';
select test.expect(test.n('select * from public.trusted_contacts') = 0, 'dave cannot see a request meant for bob');
select test.expect(test.rows_changed($$update public.trusted_contacts set status = 'accepted'$$) = 0, 'dave cannot accept a request meant for bob');
select test.expect(test.n('select * from public.profiles') = 1, 'dave sees only himself');
reset role;

set role authenticated;
set request.jwt.claim.sub to :'bob';
select test.expect(test.n('select * from public.trusted_contacts') = 1, 'bob sees the request');
select test.expect((select full_name from public.profiles where id = :'alice') = 'Alice A', 'bob can see the name of who asked');
reset role;

\echo
\echo === E. Location sharing ===
set role authenticated;
set request.jwt.claim.sub to :'alice';
select test.must_fail($$insert into public.location_shares (owner_id,x,y,mode,expires_at) values (auth.uid(),0.5,0.5,'live',now()+interval '10 years')$$,
  'no direct insert (the timer cannot be forged)', 'permission denied');
select test.expect(public.start_location_sharing(30, 0.5, 0.5, 'live', false)
  between now() + interval '29 minutes' and now() + interval '31 minutes', 'start sharing: server sets the end time from the minutes');
select test.expect(test.n('select * from public.location_shares') = 1, 'alice sees her own share');
select test.must_fail($$select public.start_location_sharing(121, 0.5, 0.5, 'live', false)$$, 'more than 2 hours', 'between 1 and 120');
select test.must_fail($$select public.start_location_sharing(0, 0.5, 0.5, 'live', false)$$, 'zero minutes', 'between 1 and 120');
select test.must_fail($$select public.start_location_sharing(15, 0.5, 0.5, 'gps', false)$$, 'invalid mode', 'mode');
select test.must_fail($$select public.start_location_sharing(15, 2, 0.5, 'live', false)$$, 'x outside the map', 'on the map');
select test.must_fail($$select public.start_location_sharing(15, 0.5, null, 'live', false)$$, 'missing y', 'on the map');
select test.expect(test.n('select * from public.location_shares') = 1, 'failed attempts did not disturb the running share');
select test.expect(test.rows_changed('update public.location_shares set x = 0.2, y = 0.3') = 1, 'alice can move her pin');
select test.must_fail($$update public.location_shares set expires_at = now() + interval '1 day'$$, 'alice cannot extend the timer', 'permission denied');
select test.must_fail($$update public.location_shares set started_at = now() + interval '1 day'$$, 'alice cannot change the start time', 'permission denied');
reset role;

-- Bob has only a PENDING request so far, so he must see nothing.
set role authenticated;
set request.jwt.claim.sub to :'bob';
select test.expect(test.n('select * from public.location_shares') = 0, 'a pending contact cannot see the location');
select test.expect(test.rows_changed($$update public.trusted_contacts set status = 'accepted'$$) = 1, 'bob accepts');
select test.expect(test.rows_changed($$update public.trusted_contacts set status = 'pending'$$) = 0, 'an accepted link cannot be put back to pending');
select test.expect(test.n('select * from public.location_shares') = 1, 'the accepted contact can see the location');
select test.expect(test.rows_changed('update public.location_shares set x = 0.9') = 0, 'a contact cannot move the pin');
select test.expect(test.rows_changed('delete from public.location_shares') = 0, 'a contact cannot stop the share');
reset role;

set role authenticated;
set request.jwt.claim.sub to :'dave';
select test.expect(test.n('select * from public.location_shares') = 0, 'a stranger cannot see the location');
reset role;

set role authenticated;
set request.jwt.claim.sub to :'carol';
select test.expect(test.n('select * from public.location_shares') = 0, 'even staff cannot see locations');
reset role;

set role authenticated;
set request.jwt.claim.sub to :'alice';
select test.expect(test.n('select * from public.trusted_contacts') = 1, 'alice now sees the accepted contact');
select test.expect((select full_name from public.profiles where id = :'bob') = 'Bob Brown', 'alice can see her accepted contact''s name');
reset role;

-- Expiry: force the end time into the past, as if the clock moved on.
update public.location_shares set started_at = now() - interval '30 minutes', expires_at = now() - interval '1 minute'
  where owner_id = :'alice';
set role authenticated;
set request.jwt.claim.sub to :'bob';
select test.expect(test.n('select * from public.location_shares') = 0, 'EXPIRED: the contact can no longer see it');
reset role;
set role authenticated;
set request.jwt.claim.sub to :'alice';
select test.expect(test.rows_changed('update public.location_shares set x = 0.1') = 0, 'EXPIRED: the owner cannot revive it by moving the pin');
reset role;
select test.expect((select count(*) from public.location_shares where expires_at < now()) = 1, 'expired row is still stored until cleanup runs');
delete from public.location_shares where expires_at < now();   -- the same statement the cron job runs
select test.expect((select count(*) from public.location_shares) = 0, 'cleanup deletes expired shares for good');

-- Restart, then stop early.
set role authenticated;
set request.jwt.claim.sub to :'alice';
select test.expect(public.start_location_sharing(120, 0.4, 0.4, 'demo', true) is not null, 'a 120 minute "until I arrive" share is allowed');
select public.start_location_sharing(15, 0.4, 0.4, 'demo', false);
select test.expect(test.n('select * from public.location_shares') = 1, 'restarting replaces the old share');
select test.expect(test.rows_changed('delete from public.location_shares') = 1, 'alice stops early');
reset role;
select test.expect((select count(*) from public.location_shares) = 0, 'after stopping nothing is stored');

-- Removing a contact ends their access.
set role authenticated;
set request.jwt.claim.sub to :'alice';
select public.start_location_sharing(60, 0.6, 0.6, 'live', false);
reset role;
set role authenticated;
set request.jwt.claim.sub to :'bob';
select test.expect(test.n('select * from public.location_shares') = 1, 'bob can see it again');
select test.expect(test.rows_changed('delete from public.trusted_contacts') = 1, 'bob removes the link');
select test.expect(test.n('select * from public.location_shares') = 0, 'after removal bob sees nothing');
reset role;

\echo
\echo === F. Device tokens ===
set role authenticated;
set request.jwt.claim.sub to :'alice';
select public.register_device_token('token-for-one-phone-0123');
select test.expect(test.n('select * from public.device_tokens') = 1, 'alice has a token');
select test.must_fail($$select public.register_device_token('short')$$, 'a too-short token', 'Invalid');
select test.must_fail($$insert into public.device_tokens (token, user_id) values ('x1234567890', auth.uid())$$, 'no direct insert', 'permission denied');
reset role;
set role authenticated;
set request.jwt.claim.sub to :'bob';
select test.expect(test.n('select * from public.device_tokens') = 0, 'bob cannot see alice''s token');
select public.register_device_token('token-for-one-phone-0123');
select test.expect(test.n('select * from public.device_tokens') = 1, 'the same phone can move to bob');
reset role;
set role authenticated;
set request.jwt.claim.sub to :'alice';
select test.expect(test.n('select * from public.device_tokens') = 0, 'and it is no longer alice''s');
reset role;

\echo
\echo === G. Not signed in (anon) can touch nothing ===
set role anon;
select test.must_fail('select * from public.profiles', 'anon: profiles', 'permission denied');
select test.must_fail('select * from public.places', 'anon: places', 'permission denied');
select test.must_fail('select * from public.emergency_contacts', 'anon: emergency_contacts', 'permission denied');
select test.must_fail('select * from public.reports', 'anon: reports', 'permission denied');
select test.must_fail('select * from public.report_details', 'anon: report_details', 'permission denied');
select test.must_fail('select * from public.trusted_contacts', 'anon: trusted_contacts', 'permission denied');
select test.must_fail('select * from public.location_shares', 'anon: location_shares', 'permission denied');
select test.must_fail('select * from public.device_tokens', 'anon: device_tokens', 'permission denied');
select test.must_fail('select * from public.contact_request_attempts', 'anon: contact_request_attempts', 'permission denied');
reset role;
set role authenticated;
set request.jwt.claim.sub to :'alice';
select test.must_fail('select * from public.contact_request_attempts', 'signed-in users cannot read the rate-limit log', 'permission denied');
reset role;

\echo
\echo === H. Contact lookup rate limit ===
set role authenticated;
set request.jwt.claim.sub to :'frank';
select public.request_trusted_contact('nobody' || g || '@example.test') from generate_series(1,20) g;
select test.must_fail($$select public.request_trusted_contact('nobody99@example.test')$$, 'the 21st lookup in an hour', 'Too many');
reset role;

\echo
\echo ALL SECURITY TESTS PASSED
