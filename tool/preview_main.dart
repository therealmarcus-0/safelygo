// DEV-ONLY PREVIEW: the real SafelyGo screens running on made-up sample data,
// with no Supabase and no internet needed. Nothing is saved anywhere.
//
//   flutter run -d linux -t tool/preview_main.dart
//   flutter run -d linux -t tool/preview_main.dart --dart-define=PREVIEW_STAFF=true
//
// It reuses the fake services from the tests (test/fakes.dart). It is never
// part of the real app: the real app starts from lib/main.dart.
import 'package:flutter/material.dart';
import 'package:safelygo/app.dart';
import 'package:safelygo/data/models.dart';
import 'package:safelygo/data/repositories.dart';
import 'package:safelygo/services/app_services.dart';
import 'package:safelygo/services/auth_service.dart';
import 'package:safelygo/services/sharing_controller.dart';

import '../test/fakes.dart';

class _CampusPlaces implements PlaceRepository {
  @override
  Future<List<Place>> list() async => const [
        Place(id: 'admissions', name: 'Admissions', kind: 'building', x: 0.50, y: 0.86, description: 'Main entrance building at the south gate'),
        Place(id: 'chapel', name: 'Chapel', kind: 'building', x: 0.20, y: 0.30, description: 'Quiet stone chapel on the west lawn'),
        Place(id: 'library', name: 'Library', kind: 'building', x: 0.50, y: 0.50, description: 'Central library on the main quad'),
        Place(id: 'data_sciences', name: 'Data Sciences Department', kind: 'building', x: 0.80, y: 0.28, description: 'Classrooms and computer labs'),
        Place(id: 'dorms', name: 'Dorms', kind: 'building', x: 0.78, y: 0.72, description: 'Apartment-style student housing'),
        Place(id: 'safety_office', name: 'Campus Safety Office', kind: 'safety_spot', x: 0.36, y: 0.76, description: 'Staffed day and night'),
        Place(id: 'blue_light_1', name: 'Blue Light Phone: Quad', kind: 'safety_spot', x: 0.50, y: 0.66, description: 'Emergency call pole by the main path'),
        Place(id: 'blue_light_2', name: 'Blue Light Phone: Dorm Path', kind: 'safety_spot', x: 0.66, y: 0.60, description: 'Emergency call pole on the dorm path'),
      ];
}

void main() {
  const staff = bool.fromEnvironment('PREVIEW_STAFF');
  final now = DateTime.now();

  Report report(String id, ReportCategory c, String place, ReportStatus s, int minutesAgo) =>
      Report(id: id, category: c, placeId: place, status: s, createdAt: now.subtract(Duration(minutes: minutesAgo)));

  final fakeReports = FakeReports([
    report('1', ReportCategory.theft, 'library', ReportStatus.newReport, 12),
    report('2', ReportCategory.safetyHazard, 'admissions', ReportStatus.newReport, 45),
    report('3', ReportCategory.medical, 'data_sciences', ReportStatus.inProgress, 90),
    report('4', ReportCategory.suspiciousActivity, 'chapel', ReportStatus.newReport, 20),
    report('5', ReportCategory.vandalism, 'chapel', ReportStatus.resolved, 600),
    for (var i = 0; i < 7; i++) report('d$i', ReportCategory.harassment, 'dorms', ReportStatus.newReport, 5 + i),
  ]);

  ReportDetails detail(String id, String who, String text) => ReportDetails(
        reportId: id, reporterId: 'x', reporterName: who, description: text,
        occurredAt: now.subtract(const Duration(minutes: 30)),
      );

  final shares = FakeLocationShares();
  final auth = FakeAuth(status: AuthStatus.signedIn);
  final sharing = SharingController(repository: shares, tracker: FakeTracker());

  final services = AppServices(
    auth: auth,
    profiles: FakeProfiles(
      Profile(id: 'me', fullName: staff ? 'Carol Cruz' : 'Alice Adams', role: staff ? 'staff' : 'student'),
    ),
    places: _CampusPlaces(),
    reports: fakeReports,
    emergencyContacts: FakeEmergencyContacts(const [
      EmergencyContact(id: 1, name: 'Campus Safety Dispatch', description: 'Urgent help, 24 hours', phone: '555-0100'),
      EmergencyContact(id: 2, name: 'Safety Escort Service', description: 'A walking escort to your door', phone: '555-0101'),
      EmergencyContact(id: 3, name: 'Health Center', description: 'Medical help on campus', phone: '555-0102'),
      EmergencyContact(id: 4, name: 'Counseling Line', description: 'Talk to someone, 24 hours', phone: '555-0103'),
    ]),
    trustedContacts: FakeTrustedContacts(const [
      ContactLink(id: 'a', personId: 'bob', personName: 'Bob Brown', direction: ContactDirection.iShareWithThem, accepted: true),
      ContactLink(id: 'b', personId: 'erin', personName: 'Erin Estes', direction: ContactDirection.theyShareWithMe, accepted: true),
      ContactLink(id: 'c', personId: 'dave', personName: 'Dave Diaz', direction: ContactDirection.theyShareWithMe, accepted: false),
    ]),
    staffReports: FakeStaffReports(fakeReports, {
      '1': detail('1', 'Alice Adams', 'My bike was taken from the rack outside the library.'),
      '2': detail('2', 'Bob Brown', 'The light by the south gate is out and the steps are icy.'),
      '3': detail('3', 'Erin Estes', 'A student fainted in the lab. Help is on the way.'),
      '4': detail('4', 'Dave Diaz', 'Someone was trying door handles behind the chapel.'),
    }),
    locationShares: shares,
    sharing: sharing,
    callNumber: (_) async => true, // preview never opens a real dialer
  );

  // Erin is sharing her location with you, so her pin shows on the map.
  shares.pushOthers([
    LocationShare(
      id: 'e', ownerId: 'erin', x: 0.30, y: 0.52, mode: ShareMode.demo, untilArrive: false,
      expiresAt: now.add(const Duration(minutes: 45)),
    ),
  ]);

  runApp(
    Directionality(
      textDirection: TextDirection.ltr, // a Banner needs this above it
      child: Banner(
        message: 'PREVIEW',
        location: BannerLocation.topEnd,
        textDirection: TextDirection.ltr,
        child: SafelyGoApp(services: services),
      ),
    ),
  );
}
