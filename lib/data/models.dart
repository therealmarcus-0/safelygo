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
  });

  final String id;
  final String name;
  final String kind; // 'building' or 'safety_spot'
  final double x;
  final double y;

  bool get isBuilding => kind == 'building';

  factory Place.fromMap(Map<String, dynamic> m) => Place(
        id: m['id'] as String,
        name: m['name'] as String,
        kind: m['kind'] as String,
        x: (m['x'] as num).toDouble(),
        y: (m['y'] as num).toDouble(),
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
