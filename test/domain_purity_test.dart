import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `lib/domain/` is the whole of the mileage logic and must stay runnable
/// without a device, so this fails the build if a Flutter or platform import
/// creeps into it.
void main() {
  test('no file in lib/domain imports Flutter or anything platform-bound', () {
    const banned = <String>[
      'package:flutter/',
      'dart:ui',
      'dart:io',
      'package:image_picker/',
      'package:path_provider/',
    ];
    final offences = <String>[];
    final files = Directory('lib/domain').listSync().whereType<File>();
    expect(files.length, greaterThanOrEqualTo(4));
    for (final file in files) {
      for (final line in file.readAsLinesSync()) {
        final t = line.trim();
        if (!t.startsWith('import ') && !t.startsWith('export ')) continue;
        for (final b in banned) {
          if (t.contains(b)) offences.add('${file.path}: $t');
        }
      }
    }
    expect(offences, isEmpty);
  });

  test('nothing in lib makes a network call', () {
    const banned = <String>[
      'package:http/',
      'dart:html',
      'HttpClient',
      'Socket.connect',
      'WebSocket',
    ];
    final offences = <String>[];
    for (final e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final src = e.readAsStringSync();
      for (final b in banned) {
        if (src.contains(b)) offences.add('${e.path}: $b');
      }
    }
    expect(offences, isEmpty);
  });
}
