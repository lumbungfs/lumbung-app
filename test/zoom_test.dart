import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Page;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumbung/main.dart';
import 'package:lumbung/session.dart';
import 'package:lumbung/transfers.dart';

/// Pinching a photo must zoom it, not swipe to the next one or close it.
void main() {
  testWidgets('photos zoom with two fingers', (tester) async {
    HttpOverrides.global = null;
    tester.view
      ..physicalSize = const Size(393, 873)
      ..devicePixelRatio = 1
      ..gestureSettings = const ui.GestureSettings(physicalTouchSlop: 8); // like Android, the tests use 18
    addTearDown(tester.view.reset);
    final dir = Directory.systemTemp.createTempSync('lumbung');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => dir.path);

    late HttpServer server;
    await tester.runAsync(() async {
      final canvas = ui.PictureRecorder();
      Canvas(canvas).drawColor(Colors.teal, BlendMode.src);
      final png = (await (await canvas.endRecording().toImage(400, 300)).toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      server = await HttpServer.bind('127.0.0.1', 0);
      server.listen((r) {
        final body = switch (r.uri.path) {
          '/api/' => {
            'storages': [
              {'name': 'hdd', 'total_size': 1000, 'used_size': 10},
            ],
          },
          '/api/files' => {
            'total': 3,
            'files': [
              for (final n in ['a.png', 'b.png', 'c.png']) {'name': n, 'path': '/$n', 'storage': 'hdd', 'size': png.length, 'mod_time': '2026-01-02T10:00:00Z', 'is_dir': false, 'type': 'file'},
            ],
          },
          _ => null,
        };
        r.response.headers.contentType = body == null ? ContentType('image', 'png') : ContentType.json;
        body == null ? r.response.add(png) : r.response.write(jsonEncode(body));
        r.response.close();
      });
    });

    Future<void> settle([int n = 6]) async {
      for (var i = 0; i < n; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await tester.pump(const Duration(milliseconds: 150));
      }
    }

    File('${dir.path}/session.json').writeAsStringSync(jsonEncode({'address': 'http://127.0.0.1:${server.port}', 'token': 'T', 'stay': true}));
    final session = (await tester.runAsync(Session.open))!;
    await tester.pumpWidget(LumbungApp(session, Transfers()));
    await settle();
    await tester.tap(find.text('HDD').first);
    await settle();
    await tester.tap(find.text('b.png'));
    await settle();

    double scale() => tester.widget<InteractiveViewer>(find.byType(InteractiveViewer).first).transformationController!.value.getMaxScaleOnAxis();
    Finder close() => find.byTooltip('Close');

    // Two fingers from [from] to [to] around the middle. The first one lands earlier and already moves a little, like real fingers.
    Future<void> pinch(Offset from, Offset to, {Offset drift = Offset.zero}) async {
      const middle = Offset(196, 436);
      final one = await tester.startGesture(middle - from, pointer: 7);
      await tester.pump(const Duration(milliseconds: 16));
      await one.moveBy(drift);
      await tester.pump(const Duration(milliseconds: 16));
      final two = await tester.startGesture(middle + from, pointer: 8);
      await tester.pump(const Duration(milliseconds: 16));
      for (var i = 1; i <= 12; i++) {
        final at = Offset.lerp(from, to, i / 12)!;
        await one.moveTo(middle - at + drift);
        await two.moveTo(middle + at);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await one.up();
      await tester.pump(const Duration(milliseconds: 16));
      await two.up();
      await settle(4);
    }

    final failed = <String>[];
    for (final (name, near, far) in [
      ('sideways', const Offset(30, 0), const Offset(150, 0)),
      ('up and down', const Offset(0, 40), const Offset(0, 200)),
      ('diagonal', const Offset(25, 35), const Offset(110, 170)),
    ]) {
      for (final drift in [Offset.zero, const Offset(-6, 0), const Offset(0, 6), const Offset(-14, 0), const Offset(0, 14)]) {
        await pinch(near, far, drift: drift);
        final big = scale();
        await pinch(far, near, drift: drift);
        final small = scale();
        if (big < 2 || small > 1.05 || close().evaluate().isEmpty || find.text('b.png').evaluate().isEmpty) failed.add('$name $drift: in $big, out $small');
        if (close().evaluate().isEmpty) break;
      }
    }
    expect(failed, isEmpty);

    // One finger still goes to the next photo, and down closes it: with a flick, or slowly over a quarter of the screen.
    await tester.fling(find.byType(PageView), const Offset(-250, 0), 1200);
    await settle();
    expect(tester.widget<PageView>(find.byType(PageView)).controller!.page, 2);
    await tester.fling(find.byType(PageView), const Offset(0, 500), 1500);
    await settle();
    expect(close(), findsNothing);
    await settle();
    await tester.tap(find.text('b.png'));
    await settle();
    await tester.timedDrag(find.byType(PageView), const Offset(0, 90), const Duration(milliseconds: 600));
    await settle();
    expect(close(), findsOneWidget);
    await tester.timedDrag(find.byType(PageView), const Offset(0, 230), const Duration(milliseconds: 600));
    await settle();
    expect(close(), findsNothing);

    session.api?.close();
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => server.close(force: true));
    dir.deleteSync(recursive: true);
  }, timeout: const Timeout(Duration(seconds: 50)));
}
