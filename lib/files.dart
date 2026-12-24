// What a file is and how it is named on screen. Mirrors src/lib/data.ts and format.ts of lumbung-web.

import 'words.dart';

enum Kind { folder, image, video, audio, document, archive, code, file }

/// Lists from every storage, as in the menu.
enum Collection {
  recent('Recent', null),
  image('Photos', Kind.image),
  video('Videos', Kind.video),
  audio('Music', Kind.audio),
  document('Documents', Kind.document);

  const Collection(this._label, this.kind);
  final String _label;
  String get label => tr(_label);
  final Kind? kind;
}

enum Sort {
  newest('newest', 'Newest first'),
  oldest('oldest', 'Oldest first'),
  nameAsc('name-asc', 'Name A to Z'),
  nameDesc('name-desc', 'Name Z to A'),
  size('size', 'Largest first');

  const Sort(this.code, this._label);

  /// What the API calls it.
  final String code;
  final String _label;
  String get label => tr(_label);
}

const _extensions = {
  Kind.image: 'jpg jpeg png gif webp svg heic bmp avif',
  Kind.video: 'mp4 mkv mov webm avi m4v',
  Kind.audio: 'mp3 wav flac ogg m4a aac',
  Kind.document: 'pdf doc docx xls xlsx ppt pptx txt md csv odt ods epub',
  Kind.archive: 'zip rar 7z gz tar xz iso',
  Kind.code: 'ts tsx js jsx json svelte css html go py sh sql yml yaml xml',
};
final _kindOf = {
  for (final MapEntry(:key, :value) in _extensions.entries)
    for (final ext in value.split(' ')) ext: key,
};

/// Comma separated, the way the API wants it.
String extensionsOf(Kind kind) => (_extensions[kind] ?? '').replaceAll(' ', ',');

String extOf(String name) {
  final dot = name.lastIndexOf('.');
  return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
}

class FileItem {
  FileItem({required this.storage, required this.path, required this.name, required this.size, required this.modified, required bool folder})
    : kind = folder ? Kind.folder : _kindOf[extOf(name)] ?? Kind.file;

  /// Search results name their storage; in a folder it is the folder's.
  factory FileItem.fromJson(Map<String, dynamic> json, String storage) => FileItem(
    storage: json['storage'] as String? ?? storage,
    path: '/${(json['path'] as String).replaceFirst(RegExp('^/+'), '')}',
    name: json['name'] as String,
    size: (json['size'] as num).toInt(),
    modified: DateTime.parse(json['mod_time'] as String).toLocal(),
    folder: json['is_dir'] as bool,
  );

  final String storage;

  /// From the storage's root: `/a/b.txt`.
  final String path;
  final String name;
  final int size;
  final DateTime modified;
  final Kind kind;

  bool get isFolder => kind == Kind.folder;
  String get id => '$storage$path';
  Place get place => Place(storage, path);
  Place get parent => place.parent;

  /// Changes with the content, so a kept copy is never outdated.
  int get version => modified.millisecondsSinceEpoch;
}

/// A folder: `Place('hdd', '/')` is a whole storage.
class Place {
  const Place(this.storage, this.path);
  final String storage;
  final String path;

  bool get isRoot => path == '/';
  String get name => isRoot ? storage.toUpperCase() : path.substring(path.lastIndexOf('/') + 1);
  Place get parent => Place(storage, path.lastIndexOf('/') <= 0 ? '/' : path.substring(0, path.lastIndexOf('/')));
  String child(String name) => isRoot ? '/$name' : '$path/$name';
}

class Storage {
  Storage.fromJson(Map<String, dynamic> json)
    : name = json['name'] as String,
      total = (json['total_size'] as num).toInt(),
      used = (json['used_size'] as num).toInt();
  final String name;

  /// 0 when unknown.
  final int total;
  final int used;
}

/// Large photos keep their icon: the whole file would be downloaded for a small tile.
// ponytail: real photo thumbnails need the API to resize them, like it does for video.
const _tileBytes = 4 * 1024 * 1024;
bool hasTile(FileItem f) => f.kind == Kind.video || (f.kind == Kind.image && extOf(f.name) != 'svg' && f.size <= _tileBytes);

/// What is wrong with a new name, if anything.
String? nameProblem(String n) {
  final bad = n.isEmpty || n.length > 255 || n == '.' || n == '..' || n.contains(RegExp(r'[\\/\x00-\x1f]'));
  return bad ? tr('Use a name without slashes.') : null;
}

/// 1536 → "1.5 KB"
String formatSize(int bytes) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var n = bytes.toDouble();
  var i = 0;
  while (n >= 1024 && i < units.length - 1) {
    n /= 1024;
    i++;
  }
  return '${i > 0 && n < 100 ? n.toStringAsFixed(1) : n.round()} ${units[i]}';
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "Today, 14:02", "Yesterday", "3 Dec" or "3 Dec 2025"
String formatDate(DateTime d, [DateTime? now]) {
  now ??= DateTime.now();
  final midnight = DateTime(now.year, now.month, now.day);
  // Until midnight, not until now: the clock of the server may be a little ahead.
  if (!d.isBefore(midnight) && d.isBefore(DateTime(now.year, now.month, now.day + 1))) return tr('Today, {}', ['${'${d.hour}'.padLeft(2, '0')}:${'${d.minute}'.padLeft(2, '0')}']);
  if (d.isBefore(midnight) && !d.isBefore(DateTime(now.year, now.month, now.day - 1))) return tr('Yesterday');
  return '${d.day} ${tr(_months[d.month - 1])}${d.year == now.year ? '' : ' ${d.year}'}';
}
