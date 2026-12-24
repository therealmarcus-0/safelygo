import 'dart:typed_data';

import 'models.dart';

// These are the "what the app needs from the database" lists. The screens only
// talk to these, never to Supabase directly. That keeps the screens simple and
// lets the tests use fake versions (see test/fakes.dart).

abstract class ProfileRepository {
  /// The signed-in person's own profile (name and role).
  Future<Profile> loadMine();
}

abstract class PlaceRepository {
  /// All buildings and safety spots, sorted by name.
  Future<List<Place>> list();
}

abstract class ReportRepository {
  /// Every report, newest first, kept up to date live.
  Stream<List<Report>> watch();

  /// Uploads the photo (if any), then sends the report. Throws
  /// [FriendlyException] with a message that is safe to show.
  Future<void> submit(NewReport report);
}

abstract class EmergencyContactRepository {
  /// The emergency directory in display order.
  Future<List<EmergencyContact>> list();
}

abstract class TrustedContactRepository {
  /// Requests sent to me, people I share with, and people sharing with me.
  Future<List<ContactLink>> list();

  /// Asks the person with this email to be a trusted contact. The reply is the
  /// same whether or not the email has an account.
  Future<String> request(String email);

  Future<void> accept(String linkId);

  /// Declines a request, or removes an accepted link.
  Future<void> remove(String linkId);
}

abstract class LocationShareRepository {
  /// My own running share, or null if I am not sharing.
  Future<LocationShare?> loadMine();

  /// Starts sharing. The server decides the end time from [minutes].
  Future<LocationShare> start({
    required int minutes,
    required double x,
    required double y,
    required ShareMode mode,
    required bool untilArrive,
  });

  Future<void> updatePosition(double x, double y);

  Future<void> stop();

  /// Shares from my accepted contacts that are still running, kept up to date.
  Stream<List<LocationShare>> watchOthers();
}

/// What campus safety staff can do beyond what students can. Students' calls
/// to any of these are refused by the database, not just hidden in the app.
abstract class StaffReportRepository {
  /// The private details (who sent it, description, photo) of every report.
  Future<Map<String, ReportDetails>> loadAllDetails();

  /// Moves a report to a new status. Throws [FriendlyException] if refused.
  Future<void> setStatus(String reportId, ReportStatus status);

  /// The photo's bytes, or null if there is none.
  Future<Uint8List?> downloadPhoto(String path);
}
