import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lumbung/files.dart';
import 'package:lumbung/words.dart';

void main() {
  tearDown(() => indonesian = false);

  test('every text of the app is in words.dart', () {
    final used = <String>{};
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart') && !f.path.endsWith('words.dart'))) {
      final code = file.readAsStringSync();
      // tr('…'), tr(x ? '…' : '…'), ApiError(…, '…'), the labels of the enums and the notes on the login page.
      for (final call in RegExp(r"(?:\btr\(|ApiError\([^,()]+(?:\([^)]*\))?, |_end\()((?:[^'\n\[\]()]*'[^'\n]*')+)").allMatches(code)) {
        used.addAll(RegExp(r"'([^']*)'").allMatches(call[1]!).map((m) => m[1]!));
      }
      used.addAll(RegExp(r"Kind\.\w+: '([A-Z]\w+)'").allMatches(code).map((m) => m[1]!));
    }
    indonesian = false;
    used.addAll([for (final c in Collection.values) c.label, for (final s in Sort.values) s.label]);
    used.remove('');
    expect(used.length, greaterThan(90));
    expect(used.difference(words.keys.toSet()), isEmpty, reason: 'without Indonesian');
    for (final MapEntry(:key, :value) in words.entries) {
      expect('{}'.allMatches(value).length, '{}'.allMatches(key).length, reason: key);
    }
  });

  test('values are filled in, whatever a file is called', () {
    expect(tr('Delete "{}"?', ['a{}b']), 'Delete "a{}b"?');
    indonesian = true;
    expect(tr('Delete "{}"?', ['a{}b']), 'Hapus "a{}b"?');
    expect(tr('file {} from {} the server {}', ['x']), 'file x from {} the server {}');
    final now = DateTime(2026, 9, 1, 9);
    expect(formatDate(DateTime(2026, 9, 1, 8, 5), now), 'Hari ini, 08:05');
    expect(formatDate(DateTime(2026, 8, 17), now), '17 Agu');
  });
}
