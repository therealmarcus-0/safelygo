import 'dart:typed_data';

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

class SupabaseEmergencyContactRepository implements EmergencyContactRepository {
  SupabaseEmergencyContactRepository(this._db);
  final SupabaseClient _db;

  @override
  Future<List<EmergencyContact>> list() async {
    try {
      final rows = await _db.from('emergency_contacts').select().order('sort_order');
      return rows.map<EmergencyContact>(EmergencyContact.fromMap).toList();
    } catch (_) {
      throw const FriendlyException('Could not load the emergency contacts.');
    }
  }
}

class SupabaseTrustedContactRepository implements TrustedContactRepository {
  SupabaseTrustedContactRepository(this._db);
  final SupabaseClient _db;

  String? get _me => _db.auth.currentUser?.id;

  @override
  Future<List<ContactLink>> list() async {
    try {
      final me = _me;
      if (me == null) throw const FriendlyException('You are not signed in.');
      // The database only returns rows I am allowed to see.
      final rows = await _db.from('trusted_contacts').select();
      final otherIds = <String>{
        for (final r in rows) (r['owner_id'] == me ? r['contact_id'] : r['owner_id']) as String,
      };
      final names = <String, String>{};
      if (otherIds.isNotEmpty) {
        final people = await _db.from('profiles').select('id, full_name').inFilter('id', otherIds.toList());
        for (final p in people) {
          names[p['id'] as String] = (p['full_name'] as String?) ?? '';
        }
      }
      return [
        for (final r in rows)
          () {
            final iOwn = r['owner_id'] == me;
            final other = (iOwn ? r['contact_id'] : r['owner_id']) as String;
            final name = names[other] ?? '';
            return ContactLink(
              id: r['id'] as String,
              personId: other,
              personName: name.isEmpty ? 'A SafelyGo user' : name,
              direction: iOwn ? ContactDirection.iShareWithThem : ContactDirection.theyShareWithMe,
              accepted: r['status'] == 'accepted',
            );
          }(),
      ];
    } on FriendlyException {
      rethrow;
    } catch (_) {
      throw const FriendlyException('Could not load your trusted contacts.');
    }
  }

  @override
  Future<String> request(String email) async {
    try {
      final reply = await _db.rpc('request_trusted_contact', params: {'p_email': email});
      return reply as String;
    } on PostgrestException catch (e) {
      const known = ['Enter a valid email', 'Too many requests'];
      for (final k in known) {
        if (e.message.startsWith(k)) throw FriendlyException(e.message);
      }
      throw const FriendlyException('Could not send the request. Please try again.');
    } catch (_) {
      throw const FriendlyException('Could not reach the server. Check your connection and try again.');
    }
  }

  @override
  Future<void> accept(String linkId) async {
    try {
      final changed = await _db.from('trusted_contacts').update({'status': 'accepted'}).eq('id', linkId).select();
      if (changed.isEmpty) throw const FriendlyException('That request is no longer there.');
    } on FriendlyException {
      rethrow;
    } catch (_) {
      throw const FriendlyException('Could not accept the request. Please try again.');
    }
  }

  @override
  Future<void> remove(String linkId) async {
    try {
      await _db.from('trusted_contacts').delete().eq('id', linkId);
    } catch (_) {
      throw const FriendlyException('Could not remove that contact. Please try again.');
    }
  }
}

class SupabaseLocationShareRepository implements LocationShareRepository {
  SupabaseLocationShareRepository(this._db);
  final SupabaseClient _db;

  String? get _me => _db.auth.currentUser?.id;

  @override
  Future<LocationShare?> loadMine() async {
    try {
      final me = _me;
      if (me == null) return null;
      final row = await _db.from('location_shares').select().eq('owner_id', me).maybeSingle();
      if (row == null) return null;
      final share = LocationShare.fromMap(row);
      if (share.isActive(DateTime.now())) return share;
      // Expired by this phone's clock but still on the server (the clocks
      // disagree): remove it so contacts do not keep seeing it.
      try {
        await _db.from('location_shares').delete().eq('owner_id', me);
      } catch (_) {}
      return null;
    } catch (_) {
      return null; // not sharing, as far as we can tell
    }
  }

  @override
  Future<LocationShare> start({
    required int minutes,
    required double x,
    required double y,
    required ShareMode mode,
    required bool untilArrive,
  }) async {
    try {
      await _db.rpc('start_location_sharing', params: {
        'p_minutes': minutes,
        'p_x': x,
        'p_y': y,
        'p_mode': mode.dbValue,
        'p_until_arrive': untilArrive,
      });
      // Read the row back so the end time is the SERVER's, not a guess.
      final row = await _db.from('location_shares').select().eq('owner_id', _me!).single();
      return LocationShare.fromMap(row);
    } on PostgrestException {
      throw const FriendlyException('Could not start sharing. Please try again.');
    } catch (_) {
      throw const FriendlyException('Could not reach the server. Check your connection and try again.');
    }
  }

  @override
  Future<void> updatePosition(double x, double y) async {
    try {
      final changed = await _db.from('location_shares').update({'x': x, 'y': y}).eq('owner_id', _me!).select();
      if (changed.isEmpty) throw const FriendlyException('Sharing has already ended.');
    } on FriendlyException {
      rethrow;
    } catch (_) {
      throw const FriendlyException('Could not update your position.');
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _db.from('location_shares').delete().eq('owner_id', _me!);
    } catch (_) {
      throw const FriendlyException('Could not stop sharing on the server. Check your connection.');
    }
  }

  @override
  Stream<List<LocationShare>> watchOthers() {
    return _db.from('location_shares').stream(primaryKey: ['id']).map((rows) {
      final now = DateTime.now();
      return rows
          .map(LocationShare.fromMap)
          .where((s) => s.ownerId != _me && s.isActive(now))
          .toList();
    });
  }
}

class SupabaseStaffReportRepository implements StaffReportRepository {
  SupabaseStaffReportRepository(this._db);
  final SupabaseClient _db;

  @override
  Future<Map<String, ReportDetails>> loadAllDetails() async {
    try {
      // Staff are allowed to read every row; for a student this returns nothing.
      final rows = await _db.from('report_details').select().order('created_at', ascending: false).limit(500);
      final reporterIds = <String>{
        for (final r in rows)
          if (r['reporter_id'] != null) r['reporter_id'] as String,
      };
      final names = <String, String>{};
      if (reporterIds.isNotEmpty) {
        final people = await _db.from('profiles').select('id, full_name').inFilter('id', reporterIds.toList());
        for (final p in people) {
          names[p['id'] as String] = (p['full_name'] as String?) ?? '';
        }
      }
      return {
        for (final r in rows)
          r['report_id'] as String: ReportDetails(
            reportId: r['report_id'] as String,
            reporterId: r['reporter_id'] as String?,
            reporterName: () {
              final name = names[r['reporter_id']] ?? '';
              return name.isEmpty ? 'Unknown student' : name;
            }(),
            description: r['description'] as String,
            occurredAt: DateTime.parse(r['occurred_at'] as String).toLocal(),
            photoPath: r['photo_path'] as String?,
          ),
      };
    } catch (_) {
      throw const FriendlyException('Could not load the report details.');
    }
  }

  @override
  Future<void> setStatus(String reportId, ReportStatus status) async {
    try {
      final changed = await _db.from('reports').update({'status': status.dbValue}).eq('id', reportId).select();
      // The database silently changes nothing for non-staff, so check.
      if (changed.isEmpty) throw const FriendlyException('You are not allowed to change this report.');
    } on FriendlyException {
      rethrow;
    } catch (_) {
      throw const FriendlyException('Could not change the status. Check your connection and try again.');
    }
  }

  @override
  Future<Uint8List?> downloadPhoto(String path) async {
    try {
      return await _db.storage.from('report-photos').download(path);
    } catch (_) {
      throw const FriendlyException('Could not load the photo.');
    }
  }
}
