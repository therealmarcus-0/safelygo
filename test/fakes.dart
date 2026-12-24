import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart' show addTearDown;
import 'package:safelygo/data/models.dart';
import 'package:safelygo/data/position_tracker.dart';
import 'package:safelygo/data/repositories.dart';
import 'package:safelygo/services/app_services.dart';
import 'package:safelygo/services/auth_service.dart';
import 'package:safelygo/services/sharing_controller.dart';

// Fake versions of the services so the tests never touch the internet.

class FakeAuth implements AuthService {
  // ignore: prefer_initializing_formals (the field is private, so it cannot be a named parameter)
  FakeAuth({AuthStatus status = AuthStatus.signedOut}) : _status = status;

  AuthStatus _status;
  final _controller = StreamController<AuthStatus>.broadcast();

  // What the screens asked for, so tests can check it.
  final calls = <String>[];
  Object? signInError;
  Object? codeError;
  bool signUpNeedsCode = false;

  void emit(AuthStatus s) {
    _status = s;
    _controller.add(s);
  }

  @override
  AuthStatus get currentStatus => _status;
  @override
  Stream<AuthStatus> get statusChanges => _controller.stream;
  @override
  String? get currentEmail => 'alice@example.test';

  @override
  Future<void> signIn({required String email, required String password}) async {
    calls.add('signIn:$email');
    if (signInError != null) throw signInError!;
    emit(AuthStatus.signedIn);
  }

  @override
  Future<bool> signUp({required String name, required String email, required String password}) async {
    calls.add('signUp:$name:$email');
    if (signUpNeedsCode) return false;
    emit(AuthStatus.signedIn);
    return true;
  }

  @override
  Future<void> sendRecoveryCode(String email) async => calls.add('sendRecoveryCode:$email');

  @override
  Future<void> verifyCode({required String email, required String code, required CodeKind kind}) async {
    calls.add('verifyCode:$email:$code:${kind.name}');
    if (codeError != null) throw codeError!;
    emit(kind == CodeKind.recovery ? AuthStatus.recovery : AuthStatus.signedIn);
  }

  @override
  Future<void> setNewPassword(String password) async => calls.add('setNewPassword');

  @override
  Future<void> signOut() async {
    calls.add('signOut');
    emit(AuthStatus.signedOut);
  }
}

class FakeProfiles implements ProfileRepository {
  FakeProfiles([Profile? profile]) : _profile = profile ?? const Profile(id: 'u1', fullName: 'Alice Adams', role: 'student');
  final Profile _profile;
  @override
  Future<Profile> loadMine() async => _profile;
}

const testPlaces = [
  Place(id: 'library', name: 'Library', kind: 'building', x: 0.5, y: 0.5, description: 'Central library on the main quad'),
  Place(id: 'chapel', name: 'Chapel', kind: 'building', x: 0.2, y: 0.3),
  Place(id: 'safety_office', name: 'Campus Safety Office', kind: 'safety_spot', x: 0.36, y: 0.76, description: 'Staffed day and night'),
  Place(id: 'blue_light_1', name: 'Blue Light Phone: Quad', kind: 'safety_spot', x: 0.5, y: 0.66, description: 'Emergency call pole'),
];

class FakePlaces implements PlaceRepository {
  @override
  Future<List<Place>> list() async => testPlaces;
}

class FakeReports implements ReportRepository {
  FakeReports([List<Report> initial = const []]) : _current = initial;

  List<Report> _current;
  List<Report> get current => _current;
  final _controller = StreamController<List<Report>>.broadcast();
  final submitted = <NewReport>[];
  Object? submitError;

  void push(List<Report> reports) {
    _current = reports;
    _controller.add(reports);
  }

  @override
  Stream<List<Report>> watch() async* {
    yield _current;
    yield* _controller.stream;
  }

  @override
  Future<void> submit(NewReport report) async {
    if (submitError != null) throw submitError!;
    submitted.add(report);
  }
}

const testEmergencyContacts = [
  EmergencyContact(id: 1, name: 'Campus Safety Dispatch', description: 'Urgent help, 24 hours', phone: '555-0100'),
  EmergencyContact(id: 2, name: 'Health Center', description: 'Medical help on campus', phone: '555-0102'),
];

class FakeEmergencyContacts implements EmergencyContactRepository {
  FakeEmergencyContacts([this.contacts = testEmergencyContacts]);
  final List<EmergencyContact> contacts;
  @override
  Future<List<EmergencyContact>> list() async => contacts;
}

class FakeTrustedContacts implements TrustedContactRepository {
  FakeTrustedContacts([List<ContactLink> links = const []]) : links = [...links];

  final List<ContactLink> links;
  final calls = <String>[];
  Object? error;
  String reply = 'If that email belongs to a SafelyGo account, your request has been sent.';

  @override
  Future<List<ContactLink>> list() async => [...links];

  @override
  Future<String> request(String email) async {
    calls.add('request:$email');
    if (error != null) throw error!;
    return reply;
  }

  @override
  Future<void> accept(String linkId) async {
    calls.add('accept:$linkId');
    final i = links.indexWhere((l) => l.id == linkId);
    final old = links[i];
    links[i] = ContactLink(
        id: old.id, personId: old.personId, personName: old.personName, direction: old.direction, accepted: true);
  }

  @override
  Future<void> remove(String linkId) async {
    calls.add('remove:$linkId');
    links.removeWhere((l) => l.id == linkId);
  }
}

class FakeLocationShares implements LocationShareRepository {
  LocationShare? mine;
  final calls = <String>[];
  Object? startError;
  Object? updateError;
  Object? stopError;
  Completer<void>? startGate; // lets a test hold start() open
  final _others = StreamController<List<LocationShare>>.broadcast();
  List<LocationShare> _currentOthers = [];

  void pushOthers(List<LocationShare> shares) {
    _currentOthers = shares;
    _others.add(shares);
  }

  @override
  Future<LocationShare?> loadMine() async => mine;

  @override
  Future<LocationShare> start({
    required int minutes,
    required double x,
    required double y,
    required ShareMode mode,
    required bool untilArrive,
  }) async {
    calls.add('start:$minutes:$mode:$untilArrive');
    if (startError != null) throw startError!;
    if (startGate != null) await startGate!.future;
    return mine = LocationShare(
      id: 's1',
      ownerId: 'me',
      x: x,
      y: y,
      mode: mode,
      untilArrive: untilArrive,
      expiresAt: DateTime.now().add(Duration(minutes: minutes)),
    );
  }

  @override
  Future<void> updatePosition(double x, double y) async {
    calls.add('update');
    if (updateError != null) throw updateError!;
    mine = mine?.movedTo(x, y);
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    if (stopError != null) throw stopError!;
    mine = null;
  }

  @override
  Stream<List<LocationShare>> watchOthers() async* {
    yield _currentOthers;
    yield* _others.stream;
  }
}

class FakeTracker implements PositionTracker {
  TrackerStatus status = TrackerStatus.ready;
  final controller = StreamController<GeoFix>.broadcast();
  int prepareCalls = 0;

  @override
  Future<TrackerStatus> prepare() async {
    prepareCalls++;
    return status;
  }

  @override
  Stream<GeoFix> fixes() => controller.stream;
}

/// Stands in for the staff-only calls. Changing a status also updates the
/// fake report list, like the real database would.
class FakeStaffReports implements StaffReportRepository {
  FakeStaffReports(this.reports, [Map<String, ReportDetails>? details]) : details = details ?? {};

  final FakeReports reports;
  final Map<String, ReportDetails> details;
  final calls = <String>[];
  Object? statusError;
  Uint8List? photo;

  @override
  Future<Map<String, ReportDetails>> loadAllDetails() async => {...details};

  @override
  Future<void> setStatus(String reportId, ReportStatus status) async {
    calls.add('status:$reportId:${status.dbValue}');
    if (statusError != null) throw statusError!;
    reports.push([
      for (final r in reports.current)
        r.id == reportId
            ? Report(id: r.id, category: r.category, placeId: r.placeId, status: status, createdAt: r.createdAt)
            : r,
    ]);
  }

  @override
  Future<Uint8List?> downloadPhoto(String path) async {
    calls.add('photo:$path');
    return photo;
  }
}

const testPerson = ContactLink(
  id: 'l1',
  personId: 'u2',
  personName: 'Bob Brown',
  direction: ContactDirection.iShareWithThem,
  accepted: true,
);

AppServices buildServices({
  FakeAuth? auth,
  FakeReports? reports,
  PickedPhoto? photo,
  Profile? profile,
  List<EmergencyContact>? emergencyContacts,
  List<String>? dialed,
  bool dialSucceeds = true,
  FakeTrustedContacts? trusted,
  FakeLocationShares? shares,
  FakeTracker? tracker,
  FakeStaffReports? staff,
}) {
  final fakeShares = shares ?? FakeLocationShares();
  final fakeReports = reports ?? FakeReports();
  final sharing = SharingController(
    repository: fakeShares,
    tracker: tracker ?? FakeTracker(),
    minSecondsBetweenUpdates: 0,
  );
  // Stops the controller's timer when the test ends.
  addTearDown(sharing.dispose);
  return AppServices(
    auth: auth ?? FakeAuth(status: AuthStatus.signedIn),
    profiles: FakeProfiles(profile),
    places: FakePlaces(),
    reports: fakeReports,
    emergencyContacts: FakeEmergencyContacts(emergencyContacts ?? testEmergencyContacts),
    trustedContacts: trusted ?? FakeTrustedContacts([testPerson]),
    staffReports: staff ?? FakeStaffReports(fakeReports),
    locationShares: fakeShares,
    sharing: sharing,
    pickPhoto: (source) async => photo,
    callNumber: (number) async {
      dialed?.add(number);
      return dialSucceeds;
    },
  );
}

Report makeReport(String id, ReportCategory c, String place, ReportStatus s) =>
    Report(id: id, category: c, placeId: place, status: s, createdAt: DateTime.now());

// A real 1x1 PNG, so the form's photo preview can actually decode it.
final tinyPhoto = PickedPhoto(
  base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=='),
  'image/png',
);
