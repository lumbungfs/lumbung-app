import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'api.dart';
import 'cache.dart';
import 'files.dart';
import 'words.dart';

/// Settings and login, kept in one small file only this app can read.
class Session extends ChangeNotifier with WidgetsBindingObserver {
  Session._(this._file, this.cache, this._saved);

  static Future<Session> open() async {
    final (support, cache) = await (getApplicationSupportDirectory(), getApplicationCacheDirectory()).wait;
    final file = File('${support.path}/session.json');
    Map<String, dynamic> saved = {};
    try {
      saved = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    } catch (_) {} // first start
    final s = Session._(file, cache, saved);
    indonesian = saved['language'] == 'id';
    final token = saved['token'] as String?;
    if (token != null && s.address.isNotEmpty) s._start(token);
    WidgetsBinding.instance.addObserver(s);
    return s;
  }

  final File _file;
  final Directory cache;
  final Map<String, dynamic> _saved;

  Api? api;
  late final files = FileCache(cache);

  /// Goes up when files changed here, so every open list loads again.
  late final changes = ValueNotifier(0)..addListener(loadStorages);

  /// Null until there is something to show, or when the server never answered: then [storagesError] says why.
  List<Storage>? storages;
  Object? storagesError;

  /// Why the login page is shown, if there is something to say.
  String notice = '';

  /// Uploads and downloads must not be cut off by the lock.
  bool Function() busy = () => false;
  DateTime? _left;

  String get address => _saved['address'] as String? ?? '';
  bool get stay => _saved['stay'] as bool? ?? false;
  bool get grid => _saved['grid'] as bool? ?? true;
  Sort get sort => Sort.values.asNameMap()[_saved['sort']] ?? Sort.newest;
  ThemeMode get theme => ThemeMode.values.asNameMap()[_saved['theme']] ?? ThemeMode.system;
  set grid(bool v) => _set('grid', v);
  set sort(Sort v) => _set('sort', v.name);
  set theme(ThemeMode v) => _set('theme', v.name);

  /// What the button for it says: the language it changes to, in that language.
  String get otherLanguage => indonesian ? 'English' : 'Bahasa Indonesia';
  void switchLanguage() {
    indonesian = !indonesian;
    _set('language', indonesian ? 'id' : null); // English unless chosen
  }

  void _set(String key, Object? value) {
    value == null ? _saved.remove(key) : _saved[key] = value;
    _file.writeAsString(jsonEncode(_saved)).ignore();
    notifyListeners();
  }

  Directory get _lists => Directory('${cache.path}/lists');

  void _start(String token) {
    _lists.createSync(recursive: true);
    notice = '';
    storages = storagesError = null;
    api = Api(address, token, keep: _lists);
    loadStorages();
  }

  Future<void> loadStorages() async {
    final api = this.api;
    if (api == null) return;
    storages ??= await api.keptStorages();
    if (storages != null) notifyListeners();
    try {
      storages = await api.storages();
      storagesError = null;
    } catch (e) {
      if (api != this.api) return;
      if (e is ApiError && e.loggedOut) return expired();
      storagesError = e;
    }
    notifyListeners();
  }

  Future<void> login(String typed, String password, {required bool stay}) async {
    final base = Api.cleanAddress(typed);
    final token = await Api.login(base, password);
    _saved.addAll({'address': base, 'stay': stay});
    _start(token);
    _set('token', stay ? token : null);
  }

  void _end(String why) {
    api?.close();
    api = null;
    notice = why;
    _set('token', null);
  }

  /// The server no longer accepts the login.
  void expired() {
    if (api != null) _end('Please log in again.');
  }

  /// Also forgets every list and file kept on the phone. The server is not asked: it only clears
  /// the website's cookie, and logging out has to work without a connection.
  Future<void> logout() async {
    _end('');
    await clearCache();
  }

  Future<void> clearCache() async {
    PaintingBinding.instance.imageCache.clear();
    for (final name in ['lists', 'files']) {
      final dir = Directory('${cache.path}/$name');
      if (dir.existsSync()) await dir.delete(recursive: true);
    }
    _lists.createSync(recursive: true);
  }

  /// Without "stay logged in" the app locks after a minute out of sight.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _left = DateTime.now();
    if (state != AppLifecycleState.resumed) return;
    final left = _left;
    _left = null;
    if (left == null || stay || api == null || busy()) return;
    if (DateTime.now().difference(left) > const Duration(minutes: 1)) _end('Locked while you were away.');
  }
}

/// `context.session` anywhere below the app.
class SessionScope extends InheritedNotifier<Session> {
  const SessionScope({super.key, required Session session, required super.child}) : super(notifier: session);
}

extension SessionContext on BuildContext {
  /// Rebuilds the widget when a setting changes.
  Session get session => dependOnInheritedWidgetOfExactType<SessionScope>()!.notifier!;

  /// For use in callbacks.
  Session get readSession => getInheritedWidgetOfExactType<SessionScope>()!.notifier!;
}
