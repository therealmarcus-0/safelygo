import 'dart:typed_data';

import 'package:flutter/material.dart';

/// The 8 report categories. dbValue must match the CHECK in the reports table.
enum ReportCategory {
  suspiciousActivity('suspicious_activity', 'Suspicious Activity', Icons.visibility_outlined),
  theft('theft', 'Theft', Icons.shopping_bag_outlined),
  harassment('harassment', 'Harassment', Icons.report_gmailerrorred_outlined),
  safetyHazard('safety_hazard', 'Safety Hazard', Icons.warning_amber_outlined),
  medical('medical', 'Medical', Icons.medical_services_outlined),
  vandalism('vandalism', 'Vandalism', Icons.broken_image_outlined),
  fireSmoke('fire_smoke', 'Fire / Smoke', Icons.local_fire_department_outlined),
  other('other', 'Other', Icons.more_horiz);

  const ReportCategory(this.dbValue, this.label, this.icon);
  final String dbValue;
  final String label;
  final IconData icon;

  static ReportCategory fromDb(String value) =>
      values.firstWhere((c) => c.dbValue == value, orElse: () => other);
}

/// New -> In Progress -> Resolved. dbValue must match the reports table.
enum ReportStatus {
  newReport('new', 'New'),
  inProgress('in_progress', 'In Progress'),
  resolved('resolved', 'Resolved');

  const ReportStatus(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static ReportStatus fromDb(String value) =>
      values.firstWhere((s) => s.dbValue == value, orElse: () => newReport);
}

/// A building or safety spot. x and y are positions on the campus drawing (0 to 1).
class Place {
  const Place({
    required this.id,
    required this.name,
    required this.kind,
    required this.x,
    required this.y,
    this.description = '',
  });

  final String id;
  final String name;
  final String kind; // 'building' or 'safety_spot'
  final double x;
  final double y;
  final String description;

  bool get isBuilding => kind == 'building';

  factory Place.fromMap(Map<String, dynamic> m) => Place(
        id: m['id'] as String,
        name: m['name'] as String,
        kind: m['kind'] as String,
        x: (m['x'] as num).toDouble(),
        y: (m['y'] as num).toDouble(),
        description: (m['description'] as String?) ?? '',
      );
}

/// The PUBLIC half of a report: what every student is allowed to see.
/// (Who sent it, the description and the photo live in a private table.)
class Report {
  const Report({
    required this.id,
    required this.category,
    required this.placeId,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final ReportCategory category;
  final String placeId;
  final ReportStatus status;
  final DateTime createdAt;

  factory Report.fromMap(Map<String, dynamic> m) => Report(
        id: m['id'] as String,
        category: ReportCategory.fromDb(m['category'] as String),
        placeId: m['place_id'] as String,
        status: ReportStatus.fromDb(m['status'] as String),
        createdAt: DateTime.parse(m['created_at'] as String).toLocal(),
      );
}

/// A photo chosen by the user, ready to upload.
class PickedPhoto {
  const PickedPhoto(this.bytes, this.contentType);
  final Uint8List bytes;
  final String contentType; // 'image/jpeg' or 'image/png'
}

/// Everything the submit form collects.
class NewReport {
  const NewReport({
    required this.id,
    required this.category,
    required this.placeId,
    required this.description,
    this.occurredAt,
    this.photo,
  });

  final String id; // made by the app so the photo can be uploaded first
  final ReportCategory category;
  final String placeId;
  final String description;
  final DateTime? occurredAt; // null = "now" (the server fills it in)
  final PickedPhoto? photo;
}

/// The signed-in person's own profile row.
class Profile {
  const Profile({required this.id, required this.fullName, required this.role});

  final String id;
  final String fullName;
  final String role; // 'student' or 'staff'

  bool get isStaff => role == 'staff';

  factory Profile.fromMap(Map<String, dynamic> m) => Profile(
        id: m['id'] as String,
        fullName: (m['full_name'] as String?) ?? '',
        role: (m['role'] as String?) ?? 'student',
      );
}

/// A problem with a friendly message that is safe to show on screen.
class FriendlyException implements Exception {
  const FriendlyException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// One line of the emergency contact directory. All numbers are fake.
class EmergencyContact {
  const EmergencyContact({
    required this.id,
    required this.name,
    required this.description,
    required this.phone,
  });

  final int id;
  final String name;
  final String description;
  final String phone;

  factory EmergencyContact.fromMap(Map<String, dynamic> m) => EmergencyContact(
        id: (m['id'] as num).toInt(),
        name: m['name'] as String,
        description: (m['description'] as String?) ?? '',
        phone: m['phone'] as String,
      );
}

// ------------------------------------------------------------ trusted contacts

enum ContactDirection {
  /// They asked to share their location with me.
  theyShareWithMe,

  /// I share my location with them.
  iShareWithThem,
}

/// One trusted-contact link, seen from my side.
class ContactLink {
  const ContactLink({
    required this.id,
    required this.personId,
    required this.personName,
    required this.direction,
    required this.accepted,
  });

  final String id;
  final String personId;
  final String personName;
  final ContactDirection direction;
  final bool accepted;

  bool get isIncomingRequest => direction == ContactDirection.theyShareWithMe && !accepted;
}

// ------------------------------------------------------------ location sharing

enum ShareMode {
  live('live', 'Live'),
  demo('demo', 'Demo');

  const ShareMode(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static ShareMode fromDb(String value) => values.firstWhere((m) => m.dbValue == value, orElse: () => demo);
}

/// A shared position on the campus drawing (map units 0 to 1, never real GPS).
class LocationShare {
  const LocationShare({
    required this.id,
    required this.ownerId,
    required this.x,
    required this.y,
    required this.mode,
    required this.untilArrive,
    required this.expiresAt,
  });

  final String id;
  final String ownerId;
  final double x;
  final double y;
  final ShareMode mode;
  final bool untilArrive;
  final DateTime expiresAt;

  bool isActive(DateTime now) => now.isBefore(expiresAt);

  LocationShare movedTo(double newX, double newY) => LocationShare(
        id: id,
        ownerId: ownerId,
        x: newX,
        y: newY,
        mode: mode,
        untilArrive: untilArrive,
        expiresAt: expiresAt,
      );

  factory LocationShare.fromMap(Map<String, dynamic> m) => LocationShare(
        id: m['id'] as String,
        ownerId: m['owner_id'] as String,
        x: (m['x'] as num).toDouble(),
        y: (m['y'] as num).toDouble(),
        mode: ShareMode.fromDb(m['mode'] as String),
        untilArrive: (m['until_arrive'] as bool?) ?? false,
        expiresAt: DateTime.parse(m['expires_at'] as String).toLocal(),
      );
}

// ------------------------------------------------------------------ staff

/// The PRIVATE half of a report. Only the sender and staff can ever read it
/// (the database enforces that; see supabase/migrations).
class ReportDetails {
  const ReportDetails({
    required this.reportId,
    required this.reporterId,
    required this.reporterName,
    required this.description,
    required this.occurredAt,
    this.photoPath,
  });

  final String reportId;
  final String? reporterId; // null if that account was deleted
  final String reporterName;
  final String description;
  final DateTime occurredAt;
  final String? photoPath;
}
