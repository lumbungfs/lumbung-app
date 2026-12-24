import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart' hide Page;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumbung/icons.dart';
import 'package:lumbung/main.dart';
import 'package:lumbung/session.dart';
import 'package:lumbung/transfers.dart';
import 'package:lumbung/widgets/tiles.dart';
import 'package:lumbung/words.dart';

/// Opens the main pages on small, large and turned screens. Anything that does not fit fails the test.
void main() {
  late Directory dir;
  late HttpServer server;
  final asked = <Uri>[];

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
    asked.clear();
    server.listen((r) {
      asked.add(r.uri);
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

  for (final (name, size, text, language) in [
    ('small phone', const Size(320, 568), 1.0, 'en'),
    ('small phone, large text', const Size(320, 640), 1.5, 'en'),
    ('phone, very large text', const Size(393, 873), 2.0, 'en'),
    ('phone on its side', const Size(873, 393), 1.0, 'en'),
    ('phone on its side, large text', const Size(873, 393), 1.5, 'en'),
    ('tablet', const Size(800, 1280), 1.0, 'en'),
    ('small phone, large text, Indonesian', const Size(320, 640), 1.5, 'id'),
    ('phone, very large text, Indonesian', const Size(393, 873), 2.0, 'id'),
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

      final saved = File('${dir.path}/session.json')..writeAsStringSync(jsonEncode({'language': language}));
      final session = (await tester.runAsync(Session.open))!;
      await tester.pumpWidget(LumbungApp(session, Transfers()));
      await settle();
      expect(find.text(language == 'id' ? 'Masuk' : 'Log in'), findsWidgets);

      saved.writeAsStringSync(jsonEncode({'address': 'http://127.0.0.1:${server.port}', 'token': 'T', 'stay': true, 'language': language}));
      final open = (await tester.runAsync(Session.open))!;
      final transfers = Transfers();
      await tester.pumpWidget(LumbungApp(open, transfers, key: UniqueKey()));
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
      await tap(find.text(tr('Rename')));
      expect(find.byType(TextField), findsWidgets);
      await tap(find.text(tr('Cancel')));
      await tap(find.byIcon(Ph.list));
      expect(find.text(tr('Photos')), findsOneWidget);
      // The card of a transfer must not cover the last links.
      transfers.all.add(Transfer('foto.jpg', isUpload: true)..state = TransferState.failed);
      open.grid = false; // draws everything again
      await settle();
      await tester.drag(find.text(tr('Recent')), const Offset(0, -500));
      await settle();
      expect(find.text(tr('Log out')).hitTestable(), findsOneWidget);
      transfers.clear();
      await tester.drag(find.text(tr('Log out')), const Offset(0, 500));
      await settle();
      await tap(find.text(tr('Photos')));
      open.api?.close();
      await tester.pumpWidget(const SizedBox());
    });
  }

  /// Opens the app logged in. Also returns what taps and waits.
  Future<(Session, Future<void> Function(Finder))> openApp(WidgetTester tester, Transfers transfers) async {
    tester.view
      ..physicalSize = const Size(393, 873)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => dir.path,
    );
    File('${dir.path}/session.json').writeAsStringSync(jsonEncode({'address': 'http://127.0.0.1:${server.port}', 'token': 'T', 'stay': true, 'grid': false, 'sort': 'nameAsc'}));
    final session = (await tester.runAsync(Session.open))!;
    await tester.pumpWidget(LumbungApp(session, transfers));
    await tester.pump();
    return (
      session,
      (Finder f) async {
        await tester.tap(f.first);
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
          await tester.pump(const Duration(milliseconds: 150));
        }
      },
    );
  }

  testWidgets('Recent is always newest first, and rows end below the search box', (tester) async {
    final (session, tap) = await openApp(tester, Transfers());
    await tap(find.byIcon(Ph.list));
    await tap(find.text('Videos'));
    expect(asked.last.queryParameters['sort'], 'name-asc');
    await tap(find.byIcon(Ph.list));
    await tap(find.text('Recent'));
    expect(asked.last.queryParameters['sort'], 'newest');
    expect(find.byTooltip('Sort'), findsNothing);
    // The lines of the rows are drawn on the nearest Material and cut off at its edge.
    final paper = find.ancestor(of: find.byType(FileRow).first, matching: find.byType(Material)).first;
    expect(tester.getTopLeft(paper), tester.getTopLeft(find.byType(CustomScrollView)));
    session.api?.close();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the language changes at once and is remembered', (tester) async {
    final (session, tap) = await openApp(tester, Transfers());
    final saved = File('${dir.path}/session.json');
    await tap(find.byIcon(Ph.list));
    expect(find.text('Photos'), findsOneWidget); // English unless chosen
    await tap(find.text('Bahasa Indonesia'));
    expect(find.text('Foto'), findsOneWidget);
    expect(find.text('Penyimpanan'), findsWidgets); // the page behind the menu too
    expect(find.text('Storage'), findsNothing);
    expect(jsonDecode(saved.readAsStringSync()), containsPair('language', 'id'));
    await tap(find.text('Keluar'));
    expect(find.text('Masuk ke penyimpananmu'), findsOneWidget); // logging out keeps it
    await tap(find.text('Masuk'));
    expect(find.text('Isi kata sandimu.'), findsOneWidget);
    await tap(find.text('English'));
    expect(find.text('Log in to your storage'), findsOneWidget);
    expect(find.text('Isi kata sandimu.'), findsNothing);
    expect(jsonDecode(saved.readAsStringSync()), isNot(contains('language')));
    session.api?.close();
    await tester.pumpWidget(const SizedBox());
  });

  // From a page opened in the menu, while the server is off, and under the card of an upload: all once left the user logged in.
  for (final (name, page, off, transfer) in [
    ('from a page of the menu', 'Photos', false, null),
    ('while the server is off', null, true, null),
    ('during an upload', null, false, TransferState.running),
    ('after a failed upload', null, false, TransferState.failed),
  ]) {
    testWidgets('log out $name', (tester) async {
      final transfers = Transfers();
      if (transfer != null) {
        transfers.all.addAll([
          for (var i = 0; i < 2; i++)
            Transfer('Video liburan yang namanya panjang.mp4', isUpload: true)
              ..state = transfer
              ..problem = 'A file with this name already exists',
        ]);
      }
      // Stopping a transfer starts the downloader, which listens to the network.
      tester.binding.defaultBinaryMessenger.setMockStreamHandler(
        const EventChannel('dev.fluttercommunity.plus/connectivity_status'),
        MockStreamHandler.inline(onListen: (_, _) {}),
      );
      final (_, tap) = await openApp(tester, transfers);
      if (page != null) {
        await tap(find.byIcon(Ph.list));
        await tap(find.text(page));
      }
      if (off) await tester.runAsync(() => server.close(force: true));
      await tap(find.byIcon(Ph.list));
      await tap(find.text('Log out'));
      if (transfer == TransferState.running) {
        expect(find.text('Log in to your storage'), findsNothing); // asks first
        await tap(find.widgetWithText(FilledButton, 'Log out'));
      }
      expect(transfers.all, isEmpty);
      expect(find.text('Log in to your storage'), findsOneWidget);
      expect(File('${dir.path}/session.json').readAsStringSync(), isNot(contains('token')));
      await tester.pumpWidget(const SizedBox());
    });
  }
}
