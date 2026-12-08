import 'dart:io';

import 'package:image_picker/image_picker.dart';

/// Why a photo could not be had. Shown to the person as is.
class PhotoUnavailable implements Exception {
  const PhotoUnavailable(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Where photos of the pump display or receipt come from: the phone in real
/// use, a fake in tests.
abstract class PhotoSource {
  /// Opens the camera (or the gallery) and keeps the picture in the app's
  /// own folder. Returns its path, or null if the person backed out.
  Future<String?> capture({required bool fromGallery});

  /// Deletes a kept photo. Never throws.
  Future<void> discard(String path);
}

/// For a device with no camera or no app folder.
class NoPhotos implements PhotoSource {
  const NoPhotos();
  @override
  Future<String?> capture({required bool fromGallery}) async =>
      throw const PhotoUnavailable('Photos cannot be kept on this device.');
  @override
  Future<void> discard(String path) async {}
}

/// The phone's camera through image_picker, kept in [dir].
class DevicePhotos implements PhotoSource {
  DevicePhotos(this.dir);

  final Directory dir;
  final ImagePicker _picker = ImagePicker();

  @override
  Future<String?> capture({required bool fromGallery}) async {
    final XFile? shot;
    try {
      // A receipt stays readable at 1600 px; a full-size camera frame would
      // fill a cheap phone's storage within a few months of daily fills.
      shot = await _picker.pickImage(
        source: fromGallery ? ImageSource.gallery : ImageSource.camera,
        maxWidth: 1600,
        imageQuality: 75,
      );
    } on Exception catch (e) {
      throw PhotoUnavailable('The camera could not be opened ($e).');
    }
    if (shot == null) return null;
    try {
      await dir.create(recursive: true);
      final file = File(
        '${dir.path}/fill-${DateTime.now().microsecondsSinceEpoch}.jpg',
      );
      await file.writeAsBytes(await shot.readAsBytes(), flush: true);
      return file.path;
    } on FileSystemException catch (e) {
      throw PhotoUnavailable('The photo could not be kept: ${e.message}.');
    }
  }

  @override
  Future<void> discard(String path) async {
    try {
      // Only ever delete inside our own folder.
      if (path.startsWith(dir.path)) await File(path).delete();
    } on FileSystemException {
      // Already gone.
    }
  }
}
