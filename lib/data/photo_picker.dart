import 'package:image_picker/image_picker.dart';

import 'models.dart';

enum PhotoSource { camera, gallery }

/// Something that lets the user pick a photo. The real one is below; tests
/// pass in a fake so they do not need a phone.
typedef PhotoPicker = Future<PickedPhoto?> Function(PhotoSource source);

const maxPhotoBytes = 5 * 1024 * 1024; // same 5 MB limit as the storage bucket

/// Opens the camera or gallery. Returns null if the user backs out.
/// Throws [FriendlyException] for a file the database would refuse.
Future<PickedPhoto?> pickPhotoFromDevice(PhotoSource source) async {
  final file = await ImagePicker().pickImage(
    source: source == PhotoSource.camera ? ImageSource.camera : ImageSource.gallery,
    maxWidth: 1600, // shrinks big photos so uploads are fast
    maxHeight: 1600,
    imageQuality: 80,
  );
  if (file == null) return null;

  final name = file.name.toLowerCase();
  final String type;
  if (name.endsWith('.png')) {
    type = 'image/png';
  } else if (name.endsWith('.jpg') || name.endsWith('.jpeg')) {
    type = 'image/jpeg';
  } else {
    throw const FriendlyException('Please choose a JPEG or PNG photo.');
  }

  final bytes = await file.readAsBytes();
  if (bytes.length > maxPhotoBytes) {
    throw const FriendlyException('That photo is over 5 MB. Please choose a smaller one.');
  }
  return PickedPhoto(bytes, type);
}
