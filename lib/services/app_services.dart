import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/phone_launcher.dart';
import '../data/photo_picker.dart';
import '../data/position_tracker.dart';
import '../data/repositories.dart';
import '../data/supabase_repositories.dart';
import 'auth_service.dart';
import 'sharing_controller.dart';

/// One bundle of everything the screens need, passed down from main.dart.
/// Tests build their own bundle out of fakes.
class AppServices {
  const AppServices({
    required this.auth,
    required this.profiles,
    required this.places,
    required this.reports,
    required this.emergencyContacts,
    required this.trustedContacts,
    required this.staffReports,
    required this.locationShares,
    required this.sharing,
    this.pickPhoto = pickPhotoFromDevice,
    this.callNumber = openDialer,
  });

  final AuthService auth;
  final ProfileRepository profiles;
  final PlaceRepository places;
  final ReportRepository reports;
  final EmergencyContactRepository emergencyContacts;
  final TrustedContactRepository trustedContacts;
  final StaffReportRepository staffReports;
  final LocationShareRepository locationShares;

  /// Runs MY location share (start, stop, timer) for the whole app.
  final SharingController sharing;
  final PhotoPicker pickPhoto;
  final PhoneLauncher callNumber;

  /// The real services, backed by a Supabase client.
  factory AppServices.real(SupabaseClient client) {
    final auth = SupabaseAuthService(client);
    final shares = SupabaseLocationShareRepository(client);
    final sharing = SharingController(repository: shares, tracker: GeolocatorTracker());

    // Whenever someone is signed in, pick up a share that is still running;
    // whenever they sign out, stop tracking on this phone right away.
    auth.statusChanges.listen((status) {
      if (status == AuthStatus.signedIn) sharing.load();
      if (status == AuthStatus.signedOut) sharing.reset();
    });
    if (auth.currentStatus == AuthStatus.signedIn) sharing.load();

    return AppServices(
      auth: auth,
      profiles: SupabaseProfileRepository(client),
      places: SupabasePlaceRepository(client),
      reports: SupabaseReportRepository(client),
      emergencyContacts: SupabaseEmergencyContactRepository(client),
      trustedContacts: SupabaseTrustedContactRepository(client),
      staffReports: SupabaseStaffReportRepository(client),
      locationShares: shares,
      sharing: sharing,
    );
  }
}
