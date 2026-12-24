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
