import 'dart:async';

import 'package:flutter/material.dart' hide Page;
import 'package:flutter/services.dart';

import '../actions.dart';
import '../api.dart';
import '../file_list.dart';
import '../files.dart';
import '../icons.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/menu_drawer.dart';
import '../widgets/tiles.dart';
import '../words.dart';

/// Every page with files, like the website's folder page: a folder, a [Collection], or with
/// neither the storages. Typing in the search box turns it into search results.
class FilesScreen extends StatefulWidget {
  const FilesScreen({super.key, this.place, this.collection});
  final Place? place;
  final Collection? collection;

  @override
  State<FilesScreen> createState() => _FilesScreenState();
}

class _FilesScreenState extends State<FilesScreen> {
  late final Session _session = context.readSession;
  final _text = TextEditingController();
  Timer? _pause;

  /// Null on the page with the storages.
  FileListModel? _list;
  String _selected = '';

  String get _q => _list?.query.q ?? '';
  bool get _isHome => widget.place == null && widget.collection == null;
  bool get _showPath => widget.place == null || _q.isNotEmpty;

  /// By name or size it would not be what is recent.
  bool get _isRecent => widget.collection == Collection.recent;

  /// Photos are only pictures, without names.
  bool get _isGallery => widget.collection == Collection.image && _q.isEmpty;

  @override
  void initState() {
    super.initState();
    if (!_isHome) _open(Query(place: widget.place, kind: widget.collection?.kind, sort: _isRecent ? Sort.newest : _session.sort), pageSize: _isGallery ? 60 : 25);
  }

  @override
  void dispose() {
    _pause?.cancel();
    _text.dispose();
    _close();
    super.dispose();
  }

  void _open(Query q, {int pageSize = 25}) {
    _list = FileListModel(_session.api!, q, pageSize: pageSize)..addListener(_changed);
    _session.changes.addListener(_list!.reload);
  }

  void _close() {
    if (_list == null) return;
    _session.changes.removeListener(_list!.reload);
    _list!.dispose();
    _list = null;
  }

  void _changed() {
    final e = _list?.error;
    if (e is ApiError && e.loggedOut) WidgetsBinding.instance.addPostFrameCallback((_) => _session.expired());
  }

  void _typed(String typed) {
    setState(() {}); // the clear button comes and goes
    _pause?.cancel();
    _pause = Timer(const Duration(milliseconds: 250), () => _search(typed.trim()));
  }

  void _search(String q) {
    if (!mounted || q == _q) return;
    setState(() {
      if (_isHome && q.isEmpty) {
        _close();
      } else if (_list == null) {
        _open(Query(q: q, sort: _session.sort));
      } else {
        // A search looks at every type first; back in the collection its own type counts again.
        _list!.query = _list!.query.copyWith(q: q, kind: () => q.isEmpty ? widget.collection?.kind : null);
      }
    });
  }

  void _clear() {
    _pause?.cancel();
    _text.clear();
    FocusScope.of(context).unfocus();
    _search('');
    setState(() {});
  }

  void _openItem(FileItem f) {
    FocusScope.of(context).unfocus();
    openItem(context, f, _list!);
  }

  Future<void> _menu(FileItem f, BuildContext anchor) async {
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    setState(() => _selected = f.id);
    final action = await openMenu(anchor, actionsFor(f, locate: _showPath));
    if (!mounted) return;
    setState(() => _selected = '');
    if (action != null) await runAction(context, action, f, open: () => _openItem(f));
  }

  static const _types = {
    Kind.folder: 'Folders',
    Kind.image: 'Photos',
    Kind.video: 'Videos',
    Kind.audio: 'Music',
    Kind.document: 'Documents',
    Kind.archive: 'Archives',
    Kind.code: 'Code',
  };

  Future<void> _pickType(BuildContext anchor) async {
    final now = _list!.query.kind;
    final picked = await openMenu<Object>(anchor, [Choice('', tr('All types')), for (final MapEntry(:key, :value) in _types.entries) Choice(key, tr(value))], current: now ?? '');
    if (!mounted || picked == null || picked == (now ?? '')) return;
    _list!.query = _list!.query.copyWith(kind: () => picked is Kind ? picked : null);
  }

  Future<void> _pickSort(BuildContext anchor) async {
    final sort = await openMenu(anchor, [for (final s in Sort.values) Choice(s, s.label)], current: _list!.query.sort);
    if (!mounted || sort == null || sort == _list!.query.sort) return;
    _session.sort = sort;
    _list!.query = _list!.query.copyWith(sort: sort);
  }

  Future<void> _add(BuildContext anchor) async {
    FocusScope.of(context).unfocus();
    final run = await openMenu<void Function(BuildContext, Place)>(anchor, [
      Choice(uploadInto, tr('Upload files'), icon: Ph.uploadSimple),
      Choice(newFolder, tr('New folder'), icon: Ph.folderPlus),
    ]);
    if (mounted) run?.call(context, widget.place!);
  }

  @override
  Widget build(BuildContext context) {
    final session = context.session;
    final list = _list;
    return PopScope(
      canPop: _text.text.isEmpty,
      onPopInvokedWithResult: (left, _) {
        if (!left) _clear(); // back leaves the search first
      },
      child: Scaffold(
        drawer: MenuDrawer(collection: widget.collection, storage: widget.place?.storage),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _topBar(context),
              Expanded(
                child: ListenableBuilder(
                  listenable: list ?? session,
                  builder: (context, _) => Stack(
                    children: [
                      RefreshIndicator(
                        onRefresh: list?.reload ?? session.loadStorages,
                        color: context.look.ink,
                        backgroundColor: context.look.surface,
                        child: NotificationListener<ScrollUpdateNotification>(
                          onNotification: (n) {
                            // The next page loads before the end scrolls into view.
                            if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 1200) list?.more();
                            return false;
                          },
                          // Rows draw their lines on this, so they are cut off at its edge.
                          child: Material(
                            type: MaterialType.transparency,
                            child: CustomScrollView(
                              key: ValueKey((_q, list?.query.kind, list?.query.sort)), // another list starts at its top
                              physics: const AlwaysScrollableScrollPhysics(),
                              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                              slivers: [
                                SliverToBoxAdapter(child: _heading(context, session)),
                                if (list == null) ..._storages(context, session) else ..._files(context, session, list),
                                SliverToBoxAdapter(child: SizedBox(height: 96 + MediaQuery.paddingOf(context).bottom)),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (list?.loading ?? (session.storages == null && session.storagesError == null)) const _LoadingBar(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    final look = context.look;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 10, 16, 4),
      child: Row(
        children: [
          if (widget.place?.isRoot ?? true)
            Builder(builder: (context) => IconAction(Ph.list, tr('Open menu'), onTap: () => Scaffold.of(context).openDrawer()))
          else
            IconAction(Ph.arrowLeft, tr('Back'), onTap: () => Navigator.pop(context)),
          const SizedBox(width: 6),
          Expanded(
            child: Container(
              height: 40,
              decoration: BoxDecoration(color: look.wash, borderRadius: BorderRadius.circular(8)),
              child: Row(
                children: [
                  const SizedBox(width: 12),
                  Icon(Ph.magnifyingGlass, size: 17, color: look.mute),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _text,
                      onChanged: _typed,
                      autocorrect: false,
                      textInputAction: TextInputAction.search,
                      style: const TextStyle(fontSize: 14),
                      decoration: InputDecoration(
                        hintText: tr('Search'),
                        hintStyle: TextStyle(fontSize: 14, color: look.mute),
                        contentPadding: EdgeInsets.zero,
                        enabledBorder: InputBorder.none, // the grey box around it is the field
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                  ),
                  if (_text.text.isNotEmpty) IconAction(Ph.x, tr('Clear search'), size: 15, onTap: _clear) else const SizedBox(width: 12),
                ],
              ),
            ),
          ),
          if (widget.place != null) ...[
            const SizedBox(width: 8),
            Builder(
              builder: (context) => FilledButton(
                onPressed: () => _add(context),
                style: FilledButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                child: Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [Icon(Ph.plusBold, size: 16), Text(tr('Add'))]),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// The name of the page and its buttons. Search results need neither: they start right below the box.
  Widget _heading(BuildContext context, Session session) {
    final list = _list;
    if (_q.isNotEmpty) return const SizedBox(height: 8);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: SizedBox(
        height: 40,
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(widget.collection?.label ?? widget.place?.name ?? tr('Storage'), maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall),
              ),
            ),
            if (list != null) ...[
              if (widget.collection?.kind == null) _MenuButton(Ph.funnelSimple, tr('Show only'), _pickType, on: list.query.kind != null),
              if (!_isRecent) _MenuButton(Ph.arrowsDownUp, tr('Sort'), _pickSort),
              if (!_isGallery)
                IconAction(session.grid ? Ph.listBullets : Ph.squaresFour, session.grid ? tr('Show as list') : tr('Show as grid'), onTap: () => session.grid = !session.grid),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _storages(BuildContext context, Session session) {
    final storages = session.storages;
    if (storages == null) return [if (session.storagesError != null) SliverToBoxAdapter(child: LoadError(session.storagesError!, retry: session.loadStorages))];
    return [
      if (session.storagesError != null) SliverToBoxAdapter(child: _Notice(session.storagesError!, session.loadStorages)),
      if (storages.isEmpty) SliverToBoxAdapter(child: Message(tr('The server has no storage yet'))),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList.separated(
          itemCount: storages.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) => Material(
            color: context.look.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: context.look.line)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => openStorage(context, storages[i]),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
                child: Row(
                  spacing: 14,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(color: context.look.wash, borderRadius: BorderRadius.circular(8)),
                      child: Icon(Ph.hardDrive, size: 26, color: context.look.ink),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [Text(storages[i].name.toUpperCase(), style: Theme.of(context).textTheme.titleMedium), StorageBar(storages[i])],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }

  List<Widget> _files(BuildContext context, Session session, FileListModel list) {
    final items = list.items;
    if (items == null) return [if (list.error != null) SliverToBoxAdapter(child: LoadError(list.error!, retry: list.load))];
    return [
      if (list.error != null) SliverToBoxAdapter(child: _Notice(list.error!, list.reload)),
      if (items.isEmpty) SliverToBoxAdapter(child: _empty(list)) else if (_isGallery) _gallery(context, items) else if (session.grid) ..._grid(context, items) else _rows(context, items),
      if (list.moreFailed)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 12,
              children: [
                Text(tr('Could not load more files.'), style: TextStyle(color: context.look.mute)),
                OutlinedButton(onPressed: list.more, child: Text(tr('Try again'))),
              ],
            ),
          ),
        ),
    ];
  }

  Widget _empty(FileListModel list) {
    if (_q.isNotEmpty) return Message(tr('Nothing found'));
    if (list.query.kind != null || widget.collection != null) return Message(tr('Nothing here'));
    return Message(tr('This folder is empty'));
  }

  Widget _gallery(BuildContext context, List<FileItem> items) {
    final width = MediaQuery.sizeOf(context).width;
    final columns = (width / 135).ceil();
    return SliverGrid.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: columns, crossAxisSpacing: 2, mainAxisSpacing: 2),
      itemCount: items.length,
      itemBuilder: (_, i) => PhotoTile(items[i], key: ValueKey(items[i].id), width: width / columns, onOpen: _openItem, onMenu: _menu),
    );
  }

  Widget _rows(BuildContext context, List<FileItem> items) => SliverFixedExtentList.builder(
    itemExtent: FileRow.height(context),
    itemCount: items.length,
    itemBuilder: (_, i) => FileRow(items[i], key: ValueKey(items[i].id), selected: items[i].id == _selected, showPath: _showPath, onOpen: _openItem, onMenu: _menu),
  );

  List<Widget> _grid(BuildContext context, List<FileItem> items) {
    final folders = [for (final f in items) if (f.isFolder) f];
    final files = [for (final f in items) if (!f.isFolder) f];
    final width = MediaQuery.sizeOf(context).width;
    final columns = width < 640 ? 2 : width ~/ 200;
    final cell = (width - 20 - 8 * (columns - 1)) / columns;
    return [
      if (folders.isNotEmpty)
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, files.isEmpty ? 0 : 22),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisExtent: FolderCard.height(context, _showPath),
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
            itemCount: folders.length,
            itemBuilder: (_, i) => FolderCard(folders[i], key: ValueKey(folders[i].id), selected: folders[i].id == _selected, showPath: _showPath, onOpen: _openItem, onMenu: _menu),
          ),
        ),
      if (files.isNotEmpty)
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisExtent: FileCard.height(context, cell),
              crossAxisSpacing: 8,
              mainAxisSpacing: 12,
            ),
            itemCount: files.length,
            itemBuilder: (_, i) => FileCard(files[i], key: ValueKey(files[i].id), width: cell, selected: files[i].id == _selected, showPath: _showPath, onOpen: _openItem, onMenu: _menu),
          ),
        ),
    ];
  }
}

class _MenuButton extends StatelessWidget {
  const _MenuButton(this.icon, this.label, this.onTap, {this.on = false});
  final IconData icon;
  final String label;
  final void Function(BuildContext anchor) onTap;
  final bool on;

  @override
  Widget build(BuildContext context) => IconAction(icon, label, on: on, onTap: () => onTap(context));
}

/// Above files from last time, when the server does not answer.
class _Notice extends StatelessWidget {
  const _Notice(this.error, this.retry);
  final Object error;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
    decoration: BoxDecoration(color: context.look.notice, borderRadius: BorderRadius.circular(8)),
    child: Row(
      children: [
        Expanded(
          child: Text(
            error is ApiError ? (error as ApiError).message : tr('Something went wrong'),
            style: TextStyle(color: context.look.danger),
          ),
        ),
        TextButton(onPressed: retry, style: TextButton.styleFrom(foregroundColor: context.look.danger), child: Text(tr('Try again'))),
      ],
    ),
  );
}

/// Fast answers never flash it.
class _LoadingBar extends StatefulWidget {
  const _LoadingBar();

  @override
  State<_LoadingBar> createState() => _LoadingBarState();
}

class _LoadingBarState extends State<_LoadingBar> {
  bool _show = false;
  late final _wait = Timer(const Duration(milliseconds: 150), () => setState(() => _show = true));

  @override
  void initState() {
    super.initState();
    _wait;
  }

  @override
  void dispose() {
    _wait.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _show ? const LinearProgressIndicator(minHeight: 3) : const SizedBox.shrink();
}
