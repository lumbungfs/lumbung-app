import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'api.dart';
import 'files.dart';

/// One list of files, loaded page by page. Shows what it had last time while the server answers.
class FileListModel extends ChangeNotifier {
  FileListModel(this.api, this._query, {this.pageSize = 25}) {
    load();
  }

  final Api api;
  final int pageSize;

  Query _query;
  Query get query => _query;
  set query(Query q) {
    _query = q;
    load();
  }

  /// Null until there is something to show.
  List<FileItem>? items;
  int total = 0;
  bool loading = false;

  /// Why the last load failed. [items] may still hold the files from before.
  Object? error;
  bool moreFailed = false;
  bool _loadingMore = false;
  int _version = 0; // goes up with every load, so a late answer is dropped
  bool _disposed = false;

  bool get hasMore => (items?.length ?? 0) < total;

  void _show(Page p) {
    items = p.items;
    total = p.total;
  }

  Future<void> load() async {
    final version = ++_version;
    items = null;
    error = null;
    moreFailed = false;
    loading = true;
    _tell();
    if (_query.q.isEmpty) {
      final kept = await api.keptList(_query, limit: pageSize);
      if (version != _version) return;
      if (kept != null && items == null) {
        _show(kept);
        _tell();
      }
    }
    await _fetch(version, pageSize);
  }

  /// Same place, same number of files: nothing jumps after a change.
  Future<void> reload() => _fetch(++_version, max(pageSize, items?.length ?? 0));

  Future<void> _fetch(int version, int limit) async {
    loading = true;
    _tell();
    try {
      final p = await api.list(_query, limit: limit, keepIt: limit == pageSize && _query.q.isEmpty);
      if (version != _version) return;
      _show(p);
      error = null;
      moreFailed = false;
    } catch (e) {
      if (version != _version) return;
      error = e;
    }
    loading = false;
    _tell();
  }

  Future<void> more() async {
    if (_loadingMore || loading || !hasMore) return;
    final version = _version;
    _loadingMore = true;
    if (moreFailed) {
      moreFailed = false;
      _tell();
    }
    try {
      final next = await api.list(_query, offset: items!.length, limit: pageSize);
      if (version != _version) return;
      // Files added or deleted elsewhere shift the pages, so skip what is already here.
      final have = {for (final f in items!) f.id};
      final fresh = [for (final f in next.items) if (!have.contains(f.id)) f];
      items = [...items!, ...fresh];
      total = fresh.isEmpty ? items!.length : next.total;
    } catch (_) {
      if (version == _version) moreFailed = true;
    } finally {
      _loadingMore = false;
    }
    _tell();
  }

  void _tell() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _version++;
    super.dispose();
  }
}
