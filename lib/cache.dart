import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'api.dart';
import 'files.dart';

/// Files kept on the phone, so nothing is downloaded twice.
class FileCache {
  FileCache(Directory cache) : _dir = Directory('${cache.path}/files');
  final Directory _dir;
  final _loading = <String, Future<File>>{};

  static const _limit = 500 * 1024 * 1024;

  File _place(FileItem f, bool thumb) =>
      File('${_dir.path}/${stableHash('${f.id}?${f.version}&${f.size}&$thumb')}/${f.name.length > 100 ? 'file.${extOf(f.name)}' : f.name}');

  Future<File> get(Api api, FileItem f, {bool thumb = false, void Function(double)? onProgress}) {
    final file = _place(f, thumb);
    return _loading[file.path] ??= () async {
      try {
        if (!await file.exists()) await api.save(api.fileUrl(f, thumb: thumb), file, onProgress: onProgress);
        return file;
      } finally {
        _loading.remove(file.path)?.ignore();
      }
    }();
  }

  /// Runs in the background when the app starts: the oldest files go first.
  Future<void> trim() => compute(_trim, _dir.path);
  static void _trim(String path) {
    final dir = Directory(path);
    if (!dir.existsSync()) return;
    final files = [
      for (final f in dir.listSync(recursive: true).whereType<File>()) (f, f.statSync()),
    ]..sort((a, b) => b.$2.modified.compareTo(a.$2.modified));
    var total = 0;
    for (final (file, stat) in files) {
      total += stat.size;
      if (total > _limit) file.parent.deleteSync(recursive: true);
    }
  }
}

/// A picture on the server, downloaded once and then read from the phone.
/// Wrap it in ResizeImage: a phone photo takes 48 MB of memory at full size.
class ServerImage extends ImageProvider<ServerImage> {
  const ServerImage(this.item, {required this.api, required this.cache, this.thumb = false});
  final FileItem item;
  final Api api;
  final FileCache cache;
  final bool thumb;

  @override
  Future<ServerImage> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(ServerImage key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(codec: _load(decode), scale: 1, debugLabel: item.id);

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    try {
      final file = await cache.get(api, item, thumb: thumb);
      return await decode(await ui.ImmutableBuffer.fromFilePath(file.path));
    } catch (_) {
      PaintingBinding.instance.imageCache.evict(this); // tried again next time it scrolls into view
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) => other is ServerImage && other.item.id == item.id && other.item.version == item.version && other.thumb == thumb;
  @override
  int get hashCode => Object.hash(item.id, item.version, thumb);
}
