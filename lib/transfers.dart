import 'dart:math';

import 'package:background_downloader/background_downloader.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'files.dart';
import 'words.dart';

enum TransferState { waiting, running, done, failed }

class Transfer {
  Transfer(this.name, {required this.isUpload});
  final String name;
  final bool isUpload;
  TransferState state = TransferState.waiting;
  double progress = 0;
  String problem = '';
  bool get open => state == TransferState.waiting || state == TransferState.running;

  /// Runs it again, for "Try again".
  Future<void> Function()? again;
}

/// Uploads and downloads. Android carries them, so they go on while the app is in the background.
// ponytail: the next part of a big upload is started by the app, so an upload stops if Android
// kills the app. background_downloader's LogicalTask can survive that, if it turns out to happen.
class Transfers extends ChangeNotifier {
  static const _native = MethodChannel('lumbung/files');

  /// Cloudflare refuses bodies above 100 MB and slow requests, so files go up in parts.
  static const _partBytes = 20 * 1024 * 1024;

  /// After a part got stuck: on a connection that keeps dropping only small parts arrive.
  static const _smallPartBytes = 2 * 1024 * 1024;

  /// Newest last.
  final List<Transfer> all = [];
  bool get busy => all.any((t) => t.open);
  List<Transfer> get failed => [for (final t in all) if (t.state == TransferState.failed) t];

  /// Whether the card at the bottom of every page is there.
  bool get shown => busy || failed.isNotEmpty;
  bool _ready = false;

  Future<void> _prepare() async {
    if (!_ready) {
      _ready = true;
      // Asked at the first transfer, when it is clear what it is for. Everything also works without.
      await FileDownloader().permissions.request(PermissionType.notifications);
    }
    // Every time, the language may have changed.
    FileDownloader()
      ..configureNotificationForGroup('upload', running: TaskNotification(tr('Uploading'), '{displayName}'))
      ..configureNotificationForGroup('download', running: TaskNotification(tr('Downloading'), '{displayName}'), progressBar: true);
  }

  /// For logging out: ends what is running and forgets the rest.
  void stop() {
    if (busy) {
      for (final group in ['upload', 'download']) {
        FileDownloader().cancelAll(group: group).ignore();
      }
    }
    all.clear();
    notifyListeners();
  }

  void clear() {
    all.removeWhere((t) => !t.open);
    notifyListeners();
  }

  /// Every failed one, one after another.
  Future<void> again() async {
    final jobs = failed;
    for (final t in jobs) {
      _update(t, state: TransferState.waiting);
    }
    for (final t in jobs) {
      await t.again?.call();
    }
  }

  void _update(Transfer t, {TransferState? state, double? progress, String? problem}) {
    final before = (t.state, (t.progress * 100).floor());
    t
      ..state = state ?? t.state
      ..progress = progress ?? t.progress
      ..problem = problem ?? t.problem;
    if (before != (t.state, (t.progress * 100).floor())) notifyListeners(); // not for every few bytes
  }

  Future<bool> _run(Transfer t, Future<void> Function() work) async {
    if (!all.contains(t)) return false; // stopped
    _update(t, state: TransferState.running, progress: 0, problem: '');
    try {
      await work();
      _update(t, state: TransferState.done, progress: 1);
      return true;
    } catch (e) {
      _update(t, state: TransferState.failed, problem: e is ApiError ? e.message : tr('Something went wrong'));
      if (e is! ApiError) debugPrint('transfer: $e');
      return false;
    }
  }

  /// Lets the user pick files and uploads them into [into], one after another. [replace] is
  /// asked once, at the first file that already exists. Returns how many arrived.
  Future<int> upload(Api api, Place into, {required Future<bool> Function(String name) replace}) async {
    final uris = await FileDownloader().uri.pickFiles(multipleAllowed: true);
    if (uris == null || uris.isEmpty) return 0;
    await _prepare();
    final jobs = <(Transfer, Uri, int)>[];
    for (final uri in uris) {
      final info = await _native.invokeMapMethod<String, Object>('info', '$uri');
      jobs.add((Transfer(info!['name']! as String, isUpload: true), uri, info['size']! as int));
    }
    all.addAll(jobs.map((j) => j.$1));
    notifyListeners();

    bool? answer;
    var arrived = 0;
    for (final (t, uri, size) in jobs) {
      var skipped = false;
      var overwrite = false;
      Future<void> work() async {
        if (nameProblem(t.name) != null) throw const ApiError(400, 'The name contains forbidden characters');
        if (!overwrite && await api.sizeAt(into, t.name) != null) {
          overwrite = answer ??= await replace(t.name);
          if (!overwrite) {
            skipped = true;
            return;
          }
        }
        await _upload(api, t, uri, size, into, overwrite);
      }

      t.again = () => _run(t, work);
      if (await _run(t, work) && !skipped) arrived++;
      if (skipped) all.remove(t);
    }
    notifyListeners();
    return arrived;
  }

  Future<void> _upload(Api api, Transfer t, Uri file, int size, Place into, bool overwrite) async {
    final random = Random.secure();
    final id = List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    Uri url(int offset) => api.uploadUrl(into, t.name, size: size, offset: offset, id: id, overwrite: overwrite);
    if (size == 0) return api.uploadEmpty(url(0));

    var part = _partBytes;
    for (var offset = 0; offset < size;) {
      if (!all.contains(t)) throw const ApiError(400, 'Cancelled');
      final end = min(offset + part, size);
      final result = await FileDownloader().upload(
        UriUploadTask(
          url: '${url(offset)}',
          fileUri: file,
          filename: 'part', // the server takes the name from the address
          displayName: t.name,
          httpRequestMethod: 'PUT',
          post: 'binary',
          headers: {...api.headers, 'Range': 'bytes=$offset-${end - 1}'},
          group: 'upload',
          retries: part == _partBytes ? 2 : 5,
          updates: Updates.statusAndProgress,
        ),
        onProgress: (p) => p >= 0 ? _update(t, progress: (offset + p * (end - offset)) / size) : null,
      );
      if (result.status == TaskStatus.complete) {
        offset = end;
        continue;
      }
      // The last part arrived but its answer got lost: the file is there. Not when replacing,
      // then it may be the old file.
      if (!overwrite && end == size && await api.sizeAt(into, t.name).catchError((_) => null) == size) return;
      final problem = _problem(result);
      if (!problem.isDown || part == _smallPartBytes) throw problem;
      part = _smallPartBytes; // the same place again
    }
  }

  /// Into the phone's Download folder. Returns where, or null if it failed.
  Future<String?> download(Api api, FileItem f) async {
    await _prepare();
    final t = Transfer(f.name, isUpload: false);
    all.add(t);
    String? saved;
    Future<void> work() async {
      final task = DownloadTask(
        url: '${api.fileUrl(f, download: true)}',
        headers: api.headers,
        filename: f.name.replaceAll(RegExp(r'[:*?"<>|]'), '_'),
        displayName: f.name,
        directory: 'downloads',
        baseDirectory: BaseDirectory.temporary,
        group: 'download',
        retries: 5,
        allowPause: true, // continues where a lost connection stopped
        updates: Updates.statusAndProgress,
      );
      final result = await FileDownloader().download(task, onProgress: (p) => p >= 0 ? _update(t, progress: p) : null);
      if (result.status != TaskStatus.complete) throw _problem(result);
      saved = await FileDownloader().moveToSharedStorage(task, SharedStorage.downloads);
      if (saved == null) throw const ApiError(400, 'Could not save to the Download folder');
    }

    t.again = () => _run(t, work);
    await _run(t, work);
    return saved;
  }

  ApiError _problem(TaskStatusUpdate u) => switch (u.exception is TaskHttpException ? (u.exception! as TaskHttpException).httpResponseCode : u.responseStatusCode) {
    _ when u.status == TaskStatus.canceled => const ApiError(400, 'Cancelled'),
    401 => const ApiError(401, 'Please log in again'),
    409 => const ApiError(409, 'A file with this name already exists'),
    507 => const ApiError(507, 'The disk on the server is full'),
    null => const ApiError(0, 'Connection lost'),
    final code => ApiError(code, 'The server refused it ({})'),
  };

  static Future<bool> openInOtherApp(String path) => FileDownloader().openFile(filePath: path);
}
