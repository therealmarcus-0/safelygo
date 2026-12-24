import 'dart:async';
import 'dart:convert';

import 'package:safelygo/data/models.dart';
import 'package:safelygo/data/repositories.dart';
import 'package:safelygo/services/app_services.dart';
import 'package:safelygo/services/auth_service.dart';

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
  @override
  Future<Profile> loadMine() async => const Profile(id: 'u1', fullName: 'Alice Adams', role: 'student');
}

const testPlaces = [
  Place(id: 'library', name: 'Library', kind: 'building', x: 0.5, y: 0.5),
  Place(id: 'chapel', name: 'Chapel', kind: 'building', x: 0.2, y: 0.3),
  Place(id: 'safety_office', name: 'Campus Safety Office', kind: 'safety_spot', x: 0.4, y: 0.8),
];

class FakePlaces implements PlaceRepository {
  @override
  Future<List<Place>> list() async => testPlaces;
}

class FakeReports implements ReportRepository {
  FakeReports([List<Report> initial = const []]) : _current = initial;

  List<Report> _current;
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

AppServices buildServices({FakeAuth? auth, FakeReports? reports, PickedPhoto? photo}) {
  return AppServices(
    auth: auth ?? FakeAuth(status: AuthStatus.signedIn),
    profiles: FakeProfiles(),
    places: FakePlaces(),
    reports: reports ?? FakeReports(),
    pickPhoto: (source) async => photo,
  );
}

Report makeReport(String id, ReportCategory c, String place, ReportStatus s) =>
    Report(id: id, category: c, placeId: place, status: s, createdAt: DateTime.now());

// A real 1x1 PNG, so the form's photo preview can actually decode it.
final tinyPhoto = PickedPhoto(
  base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=='),
  'image/png',
);
