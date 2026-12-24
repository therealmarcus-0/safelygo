import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/photo_picker.dart';
import '../data/repositories.dart';
import '../data/supabase_repositories.dart';
import 'auth_service.dart';

/// One bundle of everything the screens need, passed down from main.dart.
/// Tests build their own bundle out of fakes.
class AppServices {
  const AppServices({
    required this.auth,
    required this.profiles,
    required this.places,
    required this.reports,
    this.pickPhoto = pickPhotoFromDevice,
  });

  final AuthService auth;
  final ProfileRepository profiles;
  final PlaceRepository places;
  final ReportRepository reports;
  final PhotoPicker pickPhoto;

  /// The real services, backed by a Supabase client.
  factory AppServices.real(SupabaseClient client) => AppServices(
        auth: SupabaseAuthService(client),
        profiles: SupabaseProfileRepository(client),
        places: SupabasePlaceRepository(client),
        reports: SupabaseReportRepository(client),
      );
}
