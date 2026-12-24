-- SafelyGo migration 5 of 5: sample campus data.
-- Run AFTER migration 4. Safe to run again: it updates rows instead of duplicating.
--
-- Scholars University is fictional. Everything here is invented.
-- x and y are positions on the campus drawing, from 0 to 1 (0,0 = top-left).

insert into public.places (id, name, kind, x, y, description) values
  ('admissions',     'Admissions',                'building',    0.50, 0.86, 'Main entrance building at the south gate'),
  ('chapel',         'Chapel',                    'building',    0.20, 0.30, 'Quiet stone chapel on the west lawn'),
  ('library',        'Library',                   'building',    0.50, 0.50, 'Central library on the main quad'),
  ('data_sciences',  'Data Sciences Department',  'building',    0.80, 0.28, 'Classrooms and computer labs'),
  ('dorms',          'Dorms',                     'building',    0.78, 0.72, 'Apartment-style student housing'),
  ('safety_office',  'Campus Safety Office',      'safety_spot', 0.36, 0.76, 'Staffed day and night'),
  ('blue_light_1',   'Blue Light Phone: Quad',    'safety_spot', 0.50, 0.66, 'Emergency call pole by the main path'),
  ('blue_light_2',   'Blue Light Phone: Dorm Path', 'safety_spot', 0.66, 0.60, 'Emergency call pole on the dorm path')
on conflict (id) do update set
  name = excluded.name, kind = excluded.kind,
  x = excluded.x, y = excluded.y, description = excluded.description;

-- Fake numbers only. The table rejects anything outside 555-0100 to 555-0199.
-- The list is cleared and re-added so running this file twice does not duplicate it.
delete from public.emergency_contacts;

insert into public.emergency_contacts (name, description, phone, sort_order) values
  ('Campus Safety Dispatch', 'Urgent help, 24 hours',        '555-0100', 1),
  ('Safety Escort Service',  'A walking escort to your door', '555-0101', 2),
  ('Health Center',          'Medical help on campus',        '555-0102', 3),
  ('Counseling Line',        'Talk to someone, 24 hours',     '555-0103', 4),
  ('Residence Life On-Call', 'Dorm emergencies and lockouts', '555-0104', 5),
  ('Facilities Hotline',     'Broken lights, ice, hazards',   '555-0105', 6);
