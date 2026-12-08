import 'dart:convert';
import 'dart:io';

import '../domain/fleet.dart';

/// What [FleetRepository.load] found.
class LoadResult {
  const LoadResult(this.book, {this.warning});
  final FleetBook book;

  /// Set when a stored file could not be read and was set aside.
  final String? warning;
}

/// Reads and writes the whole log as one JSON file in the app's private
/// folder. Ten vehicles filling daily for a year is a few thousand rows —
/// well under a megabyte — so one readable file beats a database engine.
///
/// There is no server and no sync. Nothing here opens a socket.
class FleetRepository {
  FleetRepository(File file) : _file = file;

  /// For a device that would not give the app a folder, and for tests. The
  /// app still computes mileage; it just cannot keep anything.
  FleetRepository.memory() : _file = null;

  static const String fileName = 'fuel_log.v1.json';

  final File? _file;

  bool get isPersistent => _file != null;

  /// Opens the stored log. A file that does not parse is never overwritten:
  /// it is renamed aside, so a bug or a bad edit cannot destroy the only copy.
  LoadResult load() {
    final file = _file;
    if (file == null || !file.existsSync()) {
      return const LoadResult(FleetBook.empty);
    }
    try {
      final raw = file.readAsStringSync();
      if (raw.trim().isEmpty) return const LoadResult(FleetBook.empty);
      return LoadResult(FleetBook.fromJson(jsonDecode(raw)));
    } on FormatException catch (e) {
      final aside =
          '${file.path}.unreadable-'
          '${DateTime.now().toUtc().millisecondsSinceEpoch}';
      try {
        file.renameSync(aside);
      } on FileSystemException {
        // Leave it where it is; save() will then fail loudly instead.
      }
      return LoadResult(
        FleetBook.empty,
        warning:
            'The stored log could not be read (${e.message}) and was kept '
            'aside as ${aside.split('/').last}.',
      );
    } on FileSystemException catch (e) {
      return LoadResult(
        FleetBook.empty,
        warning: 'The stored log could not be opened: ${e.message}.',
      );
    }
  }

  /// Writes to a temporary file and renames it over the old one, so a crash
  /// mid-write leaves the previous log intact. Returns false on failure.
  Future<bool> save(FleetBook book) async {
    final file = _file;
    if (file == null) return false;
    try {
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(jsonEncode(book.toJson()), flush: true);
      await tmp.rename(file.path);
      return true;
    } on FileSystemException {
      return false;
    }
  }
}
