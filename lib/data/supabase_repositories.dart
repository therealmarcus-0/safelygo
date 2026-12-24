import 'package:supabase_flutter/supabase_flutter.dart';

import 'models.dart';
import 'repositories.dart';

// The real versions of the repositories, talking to Supabase.
// What each person may read or write is decided by the database's security
// rules (supabase/migrations), not by this code.

class SupabaseProfileRepository implements ProfileRepository {
  SupabaseProfileRepository(this._db);
  final SupabaseClient _db;

  @override
  Future<Profile> loadMine() async {
    try {
      final uid = _db.auth.currentUser?.id;
      if (uid == null) throw const FriendlyException('You are not signed in.');
      final row = await _db.from('profiles').select().eq('id', uid).single();
      return Profile.fromMap(row);
    } on FriendlyException {
      rethrow;
    } catch (_) {
      throw const FriendlyException('Could not load your profile.');
    }
  }
}

class SupabasePlaceRepository implements PlaceRepository {
  SupabasePlaceRepository(this._db);
  final SupabaseClient _db;

  @override
  Future<List<Place>> list() async {
    try {
      final rows = await _db.from('places').select().order('name');
      return rows.map<Place>(Place.fromMap).toList();
    } catch (_) {
      throw const FriendlyException('Could not load the campus places.');
    }
  }
}

class SupabaseReportRepository implements ReportRepository {
  SupabaseReportRepository(this._db);
  final SupabaseClient _db;

  static const _photoBucket = 'report-photos';

  @override
  Stream<List<Report>> watch() {
    return _db
        .from('reports')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .limit(200)
        .map((rows) => rows.map(Report.fromMap).toList());
  }

  @override
  Future<void> submit(NewReport report) async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) throw const FriendlyException('You are not signed in.');

    final photo = report.photo;
    final photoPath = '$uid/${report.id}'; // the database requires exactly this

    try {
      if (photo != null) {
        await _db.storage.from(_photoBucket).uploadBinary(
              photoPath,
              photo.bytes,
              fileOptions: FileOptions(contentType: photo.contentType),
            );
      }
      await _db.rpc('submit_report', params: {
        'p_report_id': report.id,
        'p_category': report.category.dbValue,
        'p_place_id': report.placeId,
        'p_description': report.description,
        'p_occurred_at': report.occurredAt?.toUtc().toIso8601String(),
        'p_has_photo': photo != null,
      });
    } on PostgrestException catch (e) {
      await _removePhotoQuietly(photo != null, photoPath);
      throw FriendlyException(_cleanDbMessage(e));
    } on StorageException {
      throw const FriendlyException('The photo could not be uploaded. Try again or send without it.');
    } catch (_) {
      // A network error: the report may or may not have been saved, so do NOT
      // delete the photo (it could belong to a report that really was sent).
      throw const FriendlyException('Could not reach the server. Check your connection and try again.');
    }
  }

  // If sending failed after the photo went up, delete the orphaned photo.
  Future<void> _removePhotoQuietly(bool hadPhoto, String path) async {
    if (!hadPhoto) return;
    try {
      await _db.storage.from(_photoBucket).remove([path]);
    } catch (_) {
      // Nothing more we can do; the photo is private to this user anyway.
    }
  }

  // The messages written inside submit_report() are meant for people
  // ("Description must be 1 to 500 characters"). Anything else is generic.
  String _cleanDbMessage(PostgrestException e) {
    const known = [
      'Description must be',
      'Pick a building',
      'The time cannot be in the future',
      'Too many reports',
      'The photo was not uploaded',
    ];
    for (final k in known) {
      if (e.message.startsWith(k)) return e.message;
    }
    return 'The report could not be sent. Please try again.';
  }
}
