import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart' hide Page;
import 'package:flutter_test/flutter_test.dart';
import 'package:lumbung/api.dart';
import 'package:lumbung/file_list.dart';
import 'package:lumbung/files.dart';
import 'package:lumbung/theme.dart';
import 'package:lumbung/widgets/common.dart';

FileItem file(String path, {int size = 1}) =>
    FileItem(storage: 'hdd', path: path, name: path.split('/').last, size: size, modified: DateTime(2026, 5, 1), folder: false);

/// A server that answers with [handle].
Future<(HttpServer, String)> serve(void Function(HttpRequest) handle) async {
  final server = await HttpServer.bind('127.0.0.1', 0);
  server.listen(handle);
  return (server, 'http://127.0.0.1:${server.port}');
}

void answer(HttpRequest r, int status, Object body) {
  r.response
    ..statusCode = status
    ..headers.contentType = ContentType.json
    ..write(body is String ? body : jsonEncode(body))
    ..close();
}

void main() {
  setUp(() => HttpOverrides.global = null); // widget tests replace the network, these tests use a real one

  test('places', () {
    const p = Place('hdd', '/a/b c');
    expect(p.name, 'b c');
    expect(p.child('x.txt'), '/a/b c/x.txt');
    expect(const Place('hdd', '/').child('x'), '/x');
    expect(const Place('hdd', '/a').parent.isRoot, true);
  });

  test('names, sizes and dates', () {
    for (final bad in ['', '.', '..', 'a/b', r'a\b', 'a\nb']) {
      expect(nameProblem(bad), isNotNull, reason: bad);
    }
    expect(nameProblem('Bali #1 & 50%.jpg'), isNull);
    expect([formatSize(0), formatSize(1536), formatSize(1024 * 1024 * 150)], ['0 B', '1.5 KB', '150 MB']);
    final now = DateTime(2026, 1, 1, 9);
    expect(formatDate(DateTime(2026, 1, 1, 8, 5), now), 'Today, 08:05');
    expect(formatDate(now.add(const Duration(seconds: 2)), now), startsWith('Today'));
    expect(formatDate(DateTime(2025, 12, 31, 23), now), 'Yesterday');
    expect(formatDate(DateTime(2025, 12, 3), now), '3 Dec 2025');
    expect(hasTile(file('/a.jpg')), true);
    expect(hasTile(file('/a.jpg', size: 9 << 20)), false);
  });

  test('typed addresses', () {
    expect(Api.cleanAddress(' nas.example.com/ '), 'https://nas.example.com');
    expect(Api.cleanAddress('192.168.1.5'), 'http://192.168.1.5:3003');
    expect(Api.cleanAddress('nas:8080'), 'http://nas:8080');
    expect(Api.cleanAddress('http://nas.example.com'), 'http://nas.example.com');
  });

  test('login', () async {
    final (server, base) = await serve((r) async {
      if (r.uri.path == '/ping') return answer(r, 200, {'message': 'pong'});
      final body = jsonDecode(await utf8.decodeStream(r)) as Map;
      body['password'] == 'benar' ? answer(r, 200, {'token': 'T'}) : answer(r, 401, {'error': 'x'});
    });
    expect(await Api.login(base, 'benar'), 'T');
    await expectLater(Api.login(base, 'salah'), throwsA(isA<ApiError>().having((e) => e.message, 'message', 'Wrong password')));
    await server.close(force: true);
    await expectLater(Api.login(base, 'benar'), throwsA(isA<ApiError>().having((e) => e.isDown, 'isDown', true)));

    // The website answers every address with its own page.
    final (site, siteBase) = await serve((r) => answer(r, 200, '<!doctype html>'));
    await expectLater(Api.login(siteBase, 'benar'), throwsA(isA<ApiError>().having((e) => e.status, 'status', 404)));
    await site.close(force: true);
  });

  test('lists load page by page, survive hiccups and never show a file twice', () async {
    var all = [for (var i = 0; i < 60; i++) 'f$i.txt'];
    var broken = 0;
    final seen = <Uri>[];
    final (server, base) = await serve((r) {
      if (broken > 0) {
        broken--;
        return answer(r, 502, '<html>bad gateway</html>');
      }
      seen.add(r.uri);
      expect(r.headers.value('authorization'), 'Bearer T');
      final q = r.uri.queryParameters;
      final part = all.skip(int.parse(q['offset']!)).take(int.parse(q['limit']!));
      answer(r, 200, {
        'files': [for (final n in part) {'name': n, 'path': '/a b/$n', 'size': 1, 'mod_time': '2026-05-01T10:00:00Z', 'is_dir': false}],
        'total': all.length,
        'folders': 0,
      });
    });
    broken = 2; // tried three times
    final list = FileListModel(Api(base, 'T'), const Query(place: Place('hdd', '/a b')));
    Future<void> settle() async {
      while (list.loading) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    }

    await settle();
    expect(list.items!.length, 25);
    expect(seen.single.queryParameters, containsPair('path', '/a b'));
    all = ['new.txt', ...all]; // added elsewhere, so the next page overlaps by one
    await list.more();
    expect(list.items!.length, 49);
    expect(list.items!.map((f) => f.id).toSet().length, 49);
    await list.more();
    await list.more(); // "new.txt" sits before the first page, so this one brings nothing new
    expect(list.hasMore, false);

    broken = 3;
    await list.reload();
    expect(list.error, isA<ApiError>());
    expect(list.items, isNotEmpty); // the files from before stay
    list.dispose();
    await server.close(force: true);
  });

  test('a file that stops half way is not kept', () async {
    final dir = await Directory.systemTemp.createTemp('lumbung-app-test');
    final (server, base) = await serve((r) async {
      final socket = await r.response.detachSocket(writeHeaders: false);
      socket.write('HTTP/1.1 200 OK\r\nContent-Length: 100\r\n\r\nhalf');
      await socket.flush();
      socket.destroy();
    });
    final to = File('${dir.path}/x');
    await expectLater(Api(base, 'T').save(Uri.parse(base), to), throwsA(isA<ApiError>().having((e) => e.isDown, 'isDown', true)));
    expect(to.existsSync(), false);
    await server.close(force: true);
    await dir.delete(recursive: true);
  });

  testWidgets('a wrong name is explained, and the extension is left alone', (tester) async {
    String? got;
    await tester.pumpWidget(
      MaterialApp(
        theme: themeFor(Brightness.light),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => got = await askName(context, title: 'Rename', value: 'foto.jpg', ok: 'Rename', check: nameProblem),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.selection.textInside('foto.jpg'), 'foto');
    await tester.enterText(find.byType(TextField), 'a/b');
    await tester.tap(find.widgetWithText(FilledButton, 'Rename'));
    await tester.pumpAndSettle();
    expect(find.text('Use a name without slashes.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'baru.jpg');
    await tester.tap(find.widgetWithText(FilledButton, 'Rename'));
    await tester.pumpAndSettle();
    expect(got, 'baru.jpg');
  });
}
