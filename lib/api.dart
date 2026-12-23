import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'files.dart';

// Everything the app knows about the storage API (lumbung-api) is in this file.

class ApiError implements Exception {
  const ApiError(this.status, this.message);

  /// HTTP status, or 0 when the server could not be reached.
  final int status;
  final String message;

  /// Answers from Cloudflare or a proxy when the server behind it is off or hangs, and 0.
  static const _down = {0, 502, 503, 504, 520, 521, 522, 523, 524, 530};
  bool get isDown => _down.contains(status);
  bool get loggedOut => status == 401;

  @override
  String toString() => message;
}

/// What a list shows: a folder, or with [q], [kind] or [everywhere] files from every storage.
class Query {
  const Query({this.place, this.q = '', this.kind, this.sort = Sort.newest});
  final Place? place;
  final String q;
  final Kind? kind;
  final Sort sort;

  bool get everywhere => place == null || q.isNotEmpty;
  Query copyWith({Kind? Function()? kind, Sort? sort, String? q}) =>
      Query(place: place, q: q ?? this.q, kind: kind == null ? this.kind : kind(), sort: sort ?? this.sort);

  Map<String, String> _params(int offset, int limit) => {
    'sort': sort.code,
    'limit': '$limit',
    'offset': '$offset',
    if (kind == Kind.folder) 'type': 'folder' else if (kind != null) 'ext': extensionsOf(kind!),
    if (q.isNotEmpty) 'q': q,
    if (!everywhere) ...{'storage': place!.storage, 'path': place!.path},
  };
}

class Page {
  const Page(this.items, this.total);
  final List<FileItem> items;

  /// Everything on the server, folders included.
  final int total;
}

class Api {
  Api(this.base, this.token, {this.keep});

  /// Without a slash at the end.
  final String base;
  final String token;

  /// Where first pages are kept, so a list that was open before shows at once.
  final Directory? keep;

  // Photos load side by side, but never so many that a tap has to wait behind them.
  final _http = HttpClient()
    ..maxConnectionsPerHost = 6
    ..connectionTimeout = const Duration(seconds: 10);

  Map<String, String> get headers => {'Authorization': 'Bearer $token'};
  void close() => _http.close(force: true);

  Uri url(String path, [Map<String, String>? query]) => Uri.parse('$base/api/$path').replace(queryParameters: query);
  Uri fileUrl(FileItem f, {bool thumb = false, bool download = false}) =>
      url(download ? 'download' : 'preview', {'storage': f.storage, 'path': f.path, if (thumb) 'thumb': 'true'});

  static Future<T> _guard<T>(Future<T> Function() run, Duration timeout) async {
    try {
      return await run().timeout(timeout);
    } on TimeoutException {
      throw const ApiError(504, 'The server is taking too long to answer');
    } on IOException {
      throw const ApiError(0, 'Cannot reach the server');
    }
  }

  static Future<String> _read(HttpClientResponse res) async {
    final text = await utf8.decodeStream(res);
    if (res.statusCode == 200) return text;
    String? message;
    try {
      message = (jsonDecode(text) as Map)['error'] as String?;
    } catch (_) {} // not from the API
    final e = ApiError(res.statusCode, message ?? 'Server error (${res.statusCode})');
    throw message == null && e.isDown ? ApiError(res.statusCode, 'The server is not answering') : e;
  }

  Future<String> _send(String method, Uri uri, {Object? body, Duration timeout = const Duration(seconds: 20)}) => _guard(() async {
    final req = await _http.openUrl(method, uri);
    headers.forEach(req.headers.set);
    if (body != null) {
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(body));
    }
    return _read(await req.close());
  }, timeout);

  /// Reading is tried three times, so a short hiccup goes unnoticed. Changes are sent once.
  Future<String> _get(Uri uri) async {
    for (var attempt = 1; ; attempt++) {
      try {
        return await _send('GET', uri);
      } on ApiError catch (e) {
        if (attempt == 3 || !e.isDown || e.status == 504) rethrow;
        await Future<void>.delayed(Duration(milliseconds: attempt * 700));
      }
    }
  }

  // --- Lists

  static List<Storage> _storages(String text) => [
    for (final s in (jsonDecode(text) as Map)['storages'] as List) Storage.fromJson(s as Map<String, dynamic>),
  ];
  static Page _page(String text, String storage) {
    final json = jsonDecode(text) as Map<String, dynamic>;
    return Page(
      [for (final f in json['files'] as List? ?? const []) FileItem.fromJson(f as Map<String, dynamic>, storage)],
      json['total'] as int,
    );
  }

  Uri _listUrl(Query q, int offset, int limit) => url(q.everywhere ? 'search' : 'files', q._params(offset, limit));

  Future<List<Storage>> storages() async {
    final uri = url('');
    final text = await _get(uri);
    _keep(uri, text);
    return _storages(text);
  }

  Future<Page> list(Query q, {int offset = 0, required int limit, bool keepIt = false}) async {
    final uri = _listUrl(q, offset, limit);
    final text = await _get(uri);
    if (keepIt) _keep(uri, text);
    return _page(text, q.place?.storage ?? '');
  }

  /// The answers from last time, or null.
  Future<List<Storage>?> keptStorages() => _kept(url(''), _storages);
  Future<Page?> keptList(Query q, {required int limit}) => _kept(_listUrl(q, 0, limit), (t) => _page(t, q.place?.storage ?? ''));

  File? _keepFile(Uri uri) => keep == null ? null : File('${keep!.path}/${stableHash('$uri')}.json');

  void _keep(Uri uri, String text) {
    _keepFile(uri)?.writeAsString(text).ignore(); // only a convenience: a full phone must not break the list
  }

  Future<T?> _kept<T>(Uri uri, T Function(String) read) async {
    try {
      return read(await _keepFile(uri)!.readAsString());
    } catch (_) {
      return null; // never opened before, or from another version
    }
  }

  // --- Changes

  Future<void> addFolder(Place into, String name) => _send('POST', url('folder'), body: {'storage': into.storage, 'path': into.child(name)});
  Future<void> rename(FileItem f, String name) =>
      _send('PUT', url('rename'), body: {'storage': f.storage, 'old_path': f.path, 'new_path': f.parent.child(name)});

  /// Big folders take a while.
  Future<void> delete(FileItem f) => _send('DELETE', url('delete', {'storage': f.storage, 'path': f.path}), timeout: const Duration(seconds: 100));
  Future<void> logout() => _send('POST', url('logout'), body: const {}, timeout: const Duration(seconds: 5));

  // --- Files

  /// Size of a file on the server, or null if there is none.
  Future<int?> sizeAt(Place into, String name) => _guard(() async {
    final req = await _http.openUrl('HEAD', url('download', {'storage': into.storage, 'path': into.child(name)}));
    headers.forEach(req.headers.set);
    final res = await req.close();
    await res.drain<void>();
    if (res.statusCode == 200) return res.contentLength;
    if (res.statusCode == 401) throw const ApiError(401, 'Please log in again');
    if (res.statusCode == 404 || res.statusCode == 400) return null;
    throw ApiError(res.statusCode, 'The server is not answering');
  }, const Duration(seconds: 20));

  Uri uploadUrl(Place into, String name, {required int size, required int offset, required String id, required bool overwrite}) => url('upload', {
    'storage': into.storage,
    'path': into.child(name),
    'size': '$size',
    'offset': '$offset',
    'id': id,
    'overwrite': '$overwrite',
  });

  Future<void> uploadEmpty(Uri uri) => _send('PUT', uri);

  /// Saves [uri] as [to]. Half a file never gets that name.
  Future<void> save(Uri uri, File to, {void Function(double)? onProgress}) => _guard(() async {
    final req = await _http.getUrl(uri);
    headers.forEach(req.headers.set);
    final res = await req.close();
    if (res.statusCode != 200) await _read(res);
    await to.parent.create(recursive: true);
    final part = File('${to.path}.part');
    final sink = part.openWrite();
    var got = 0;
    try {
      // A connection that stops moving is given up; a slow one is not.
      await for (final bytes in res.timeout(const Duration(seconds: 30))) {
        sink.add(bytes);
        got += bytes.length;
        if (res.contentLength > 0) onProgress?.call(got / res.contentLength);
      }
    } finally {
      await sink.close();
    }
    await part.rename(to.path);
  }, const Duration(hours: 1));

  // --- Logging in, before there is an Api

  /// "nas.example.com" → "https://nas.example.com", "192.168.1.5" → "http://192.168.1.5:3003"
  static String cleanAddress(String typed) {
    var a = typed.trim().replaceFirst(RegExp(r'/+$'), '');
    if (a.isEmpty) return a;
    if (!a.contains('://')) {
      final host = a.split('/').first.split(':').first;
      final home = RegExp(r'^(localhost|[\d.]+|.*\.local|[^.]+)$').hasMatch(host);
      a = '${home ? 'http' : 'https'}://$a';
      if (home && !a.contains(RegExp(r':\d+'))) a = '$a:3003';
    }
    return a;
  }

  /// Returns a session token, good for 7 days.
  static Future<String> login(String base, String password) async {
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      return await _guard(() async {
        Map<String, dynamic>? pong;
        final ping = await (await http.getUrl(Uri.parse('$base/ping'))).close();
        final text = await utf8.decodeStream(ping);
        try {
          pong = jsonDecode(text) as Map<String, dynamic>;
        } catch (_) {} // a website, or an error page
        if (pong?['message'] != 'pong') {
          throw ping.statusCode >= 500
              ? ApiError(ping.statusCode, 'The server is not answering')
              : const ApiError(404, 'No Lumbung server at this address. Use the address of the server, not of the website.');
        }
        final req = await http.postUrl(Uri.parse('$base/api/login'));
        req.headers.contentType = ContentType.json;
        req.write(jsonEncode({'password': password}));
        final res = await req.close();
        if (res.statusCode == 401) throw const ApiError(401, 'Wrong password');
        return (jsonDecode(await _read(res)) as Map)['token'] as String;
      }, const Duration(seconds: 20));
    } on FormatException {
      throw const ApiError(400, 'This is not a valid address');
    } finally {
      http.close(force: true);
    }
  }
}

/// FNV-1a. Unlike hashCode it is the same after a restart, so it can name files.
String stableHash(String s) {
  var h = 0xcbf29ce484222325;
  for (final b in utf8.encode(s)) {
    h = (h ^ b) * 0x100000001b3;
  }
  return h.toRadixString(36).replaceFirst('-', 'n');
}
