import 'package:flutter/material.dart';

import 'api.dart';
import 'file_list.dart';
import 'files.dart';
import 'icons.dart';
import 'screens/files.dart';
import 'screens/viewer.dart';
import 'session.dart';
import 'transfers.dart';
import 'widgets/common.dart';

// What can be done with a file, the same from every list.

void openFolder(BuildContext context, Place place) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => FilesScreen(place: place)));

/// From the menu: a fresh start above the first page.
void _start(BuildContext context, FilesScreen page) => Navigator.of(context).pushAndRemoveUntil(
  MaterialPageRoute<void>(builder: (_) => page),
  (r) => r.isFirst && !r.willHandlePopInternally,
);
void openCollection(BuildContext context, Collection c) => _start(context, FilesScreen(collection: c));
void openStorage(BuildContext context, Storage s) => _start(context, FilesScreen(place: Place(s.name, '/')));

/// [list] has the files to swipe through.
void openItem(BuildContext context, FileItem f, FileListModel list) {
  if (f.isFolder) return openFolder(context, f.place);
  Navigator.of(context).push(ViewerRoute(f, list));
}

Future<void> downloadItem(BuildContext context, FileItem f) async {
  final transfers = TransferScope.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final saved = await transfers.download(context.readSession.api!, f);
  if (saved == null) return; // the bar at the bottom says why
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: const Text('Saved to Download'),
        action: SnackBarAction(label: 'Open', onPressed: () => Transfers.openInOtherApp(saved)),
        persist: false,
      ),
    );
}

Future<void> uploadInto(BuildContext context, Place place) async {
  final session = context.readSession;
  final arrived = await TransferScope.of(context).upload(
    session.api!,
    place,
    replace: (name) async =>
        context.mounted &&
        await confirm(
          context,
          title: '"$name" already exists',
          message: 'Replace files that already exist?',
          ok: 'Replace',
          cancel: 'Skip',
        ),
  );
  if (arrived > 0) session.changes.value++;
}

/// Runs a change on the server, then every open list loads again.
Future<void> _change(BuildContext context, String what, Future<void> Function(Api api) run) async {
  final session = context.readSession;
  try {
    await run(session.api!);
    session.changes.value++;
  } catch (e) {
    if (context.mounted) sayError(context, what, e);
    if (e is ApiError && e.isDown) session.changes.value++; // it may have worked before the answer got lost
  }
}

Future<void> newFolder(BuildContext context, Place place) async {
  final name = await askName(context, title: 'New folder', value: 'Untitled folder', ok: 'Create', check: nameProblem);
  if (name != null && context.mounted) await _change(context, 'Could not create "$name"', (api) => api.addFolder(place, name));
}

Future<void> _rename(BuildContext context, FileItem f) async {
  final name = await askName(context, title: 'Rename', value: f.name, ok: 'Rename', check: nameProblem);
  if (name != null && name != f.name && context.mounted) await _change(context, 'Could not rename "${f.name}"', (api) => api.rename(f, name));
}

Future<void> _delete(BuildContext context, FileItem f) async {
  final sure = await confirm(
    context,
    title: 'Delete "${f.name}"?',
    message: '${f.isFolder ? 'Everything inside the folder is deleted too. ' : ''}This cannot be undone.',
    ok: 'Delete',
    danger: true,
  );
  if (sure && context.mounted) await _change(context, 'Could not delete "${f.name}"', (api) => api.delete(f));
}

enum FileAction { open, download, rename, locate, delete }

/// [locate] adds "Show in folder", for lists from everywhere.
List<Choice<FileAction>> actionsFor(FileItem f, {required bool locate}) => [
  const Choice(FileAction.open, 'Open', icon: Ph.arrowSquareOut),
  if (!f.isFolder) const Choice(FileAction.download, 'Download', icon: Ph.downloadSimple),
  const Choice(FileAction.rename, 'Rename', icon: Ph.pencilSimple),
  if (locate) const Choice(FileAction.locate, 'Show in folder', icon: Ph.folderOpen),
  const Choice(FileAction.delete, 'Delete', icon: Ph.trash, danger: true),
];

Future<void> runAction(BuildContext context, FileAction action, FileItem f, {required VoidCallback open}) async {
  switch (action) {
    case FileAction.open:
      open();
    case FileAction.download:
      await downloadItem(context, f);
    case FileAction.rename:
      await _rename(context, f);
    case FileAction.locate:
      openFolder(context, f.parent);
    case FileAction.delete:
      await _delete(context, f);
  }
}

/// The one [Transfers] of the app.
class TransferScope extends InheritedNotifier<Transfers> {
  const TransferScope({super.key, required Transfers transfers, required super.child}) : super(notifier: transfers);

  static Transfers of(BuildContext context) => context.getInheritedWidgetOfExactType<TransferScope>()!.notifier!;
  static Transfers watch(BuildContext context) => context.dependOnInheritedWidgetOfExactType<TransferScope>()!.notifier!;
}
