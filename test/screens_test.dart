import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart' hide Page;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumbung/icons.dart';
import 'package:lumbung/main.dart';
import 'package:lumbung/session.dart';
import 'package:lumbung/transfers.dart';

/// Opens the main pages on small, large and turned screens. Anything that does not fit fails the test.
void main() {
  late Directory dir;
  late HttpServer server;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // The real font: the one of the tests is much wider.
    final font = FontLoader('Hanken');
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      font.addFont(File('assets/fonts/HankenGrotesk-$w.ttf').readAsBytes().then((b) => ByteData.sublistView(b)));
    }
    await font.load();
  });

  setUp(() async {
    HttpOverrides.global = null;
    dir = Directory.systemTemp.createTempSync('lumbung');
    server = await HttpServer.bind('127.0.0.1', 0);
    server.listen((r) {
      final long = 'Laporan keuangan akhir tahun yang namanya panjang banget sampai nggak muat ' * 2;
      final body = switch (r.uri.path) {
        '/api/' => {
          'storages': [
            {'name': 'hdd', 'total_size': 1000204886016, 'used_size': 933000000000},
            {'name': 'ssd-cadangan-yang-panjang-sekali', 'total_size': 240057409536, 'used_size': 1200},
          ],
        },
        '/api/files' || '/api/search' => {
          'total': 6,
          'files': [
            for (final (i, n) in ['Kerja', long, 'foto.txt', '$long.pdf', 'lagu.mp3', 'a.zip'].indexed)
              {'name': n, 'path': '/$n', 'storage': 'hdd', 'size': 123456789, 'mod_time': '2026-0${i + 1}-02T10:00:00Z', 'is_dir': i < 2, 'type': i < 2 ? 'folder' : 'file'},
          ],
        },
        _ => {'error': 'none'},
      };
      r.response
        ..statusCode = body.containsKey('error') ? 404 : 200
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(body))
        ..close();
    });
  });
  tearDown(() async {
    await server.close(force: true);
    dir.deleteSync(recursive: true);
  });

  for (final (name, size, text) in [
    ('small phone', const Size(320, 568), 1.0),
    ('small phone, large text', const Size(320, 640), 1.5),
    ('phone, very large text', const Size(393, 873), 2.0),
    ('phone on its side', const Size(873, 393), 1.0),
    ('tablet', const Size(800, 1280), 1.0),
  ]) {
    testWidgets('everything fits: $name', (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => dir.path,
      );
      Future<void> settle() async {
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
          await tester.pump(const Duration(milliseconds: 150));
        }
      }

      Future<void> tap(Finder f) async {
        await tester.tap(f.first);
        await settle();
      }

      final session = (await tester.runAsync(Session.open))!;
      await tester.pumpWidget(LumbungApp(session, Transfers()));
      await settle();
      expect(find.text('Log in'), findsWidgets);

      File('${dir.path}/session.json').writeAsStringSync(jsonEncode({'address': 'http://127.0.0.1:${server.port}', 'token': 'T', 'stay': true}));
      final open = (await tester.runAsync(Session.open))!;
      await tester.pumpWidget(LumbungApp(open, Transfers(), key: UniqueKey()));
      await settle();
      await tap(find.text('HDD'));
      expect(find.text('Kerja'), findsOneWidget);
      open.grid = false;
      await settle();
      expect(find.text('Kerja'), findsOneWidget);
      open.grid = true;
      open.theme = ThemeMode.dark;
      await settle();

      await tap(find.byIcon(Ph.dotsThreeBold));
      await tap(find.text('Rename'));
      expect(find.byType(TextField), findsWidgets);
      await tap(find.text('Cancel'));
      await tap(find.byIcon(Ph.list));
      expect(find.text('Photos'), findsOneWidget);
      await tap(find.text('Photos'));
      open.api?.close();
      await tester.pumpWidget(const SizedBox());
    });
  }
}
