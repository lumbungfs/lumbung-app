import 'dart:math';

import 'package:flutter/material.dart';

import '../cache.dart';
import '../files.dart';
import '../icons.dart';
import '../session.dart';
import '../theme.dart';
import '../words.dart';
import 'common.dart';
import 'file_icon.dart';

typedef FileTap = void Function(FileItem f);

/// The picture itself for photos and videos, the type icon for everything else.
/// [width] is how wide it is shown, so no more than that is decoded.
class FileThumb extends StatelessWidget {
  const FileThumb(this.item, {super.key, required this.width});
  final FileItem item;
  final double width;

  @override
  Widget build(BuildContext context) {
    final icon = Center(child: FileIcon(item.kind, name: item.name, size: 48));
    final session = context.readSession;
    final api = session.api;
    if (api == null || !hasTile(item)) return icon;
    final image = Image(
      image: ResizeImage(
        ServerImage(item, api: api, cache: session.files, thumb: true),
        width: (width * MediaQuery.devicePixelRatioOf(context)).round(),
        policy: ResizeImagePolicy.fit,
      ),
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      gaplessPlayback: true,
      excludeFromSemantics: true,
      frameBuilder: (_, child, frame, now) =>
          now ? child : AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: const Duration(milliseconds: 180), child: child),
      errorBuilder: (_, _, _) => icon,
    );
    if (item.kind != Kind.video) return image;
    return Stack(
      fit: StackFit.expand,
      children: [
        image,
        const Positioned(
          left: 8,
          bottom: 8,
          child: DecoratedBox(
            decoration: BoxDecoration(color: Color(0xa6000000), shape: BoxShape.circle),
            child: Padding(padding: EdgeInsets.all(6), child: Icon(Ph.playFill, size: 12, color: Colors.white)),
          ),
        ),
      ],
    );
  }
}

/// [anchor] is where a menu for [f] opens.
typedef FileMenu = void Function(FileItem f, BuildContext anchor);

class _Dots extends StatelessWidget {
  const _Dots(this.item, this.onMenu);
  final FileItem item;
  final FileMenu onMenu;

  @override
  Widget build(BuildContext context) => IconAction(Ph.dotsThreeBold, tr('Actions for {}', [item.name]), onTap: () => onMenu(item, context));
}

class _Names extends StatelessWidget {
  const _Names(this.item, this.detail);
  final FileItem item;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleMedium),
        if (detail.isNotEmpty) Text(detail, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodySmall),
      ],
    );
  }
}

/// One short thing below a name: the folder in lists from everywhere, otherwise the date.
String _detail(FileItem f, bool showPath) => showPath ? f.parent.name : f.isFolder ? '' : formatDate(f.modified);

/// How high two lines of text are, with the text size set on the phone.
double _lines(BuildContext context, int n) => MediaQuery.textScalerOf(context).scale(n * 19.5);

/// A folder, a file in the grid or a line in the list. [selected] while its menu is open.
class FolderCard extends StatelessWidget {
  const FolderCard(this.item, {super.key, required this.selected, required this.showPath, required this.onOpen, required this.onMenu});
  final FileItem item;
  final bool selected, showPath;
  final FileTap onOpen;
  final FileMenu onMenu;

  static double height(BuildContext context, bool showPath) => showPath ? 20 + _lines(context, 2) : max(54, 20 + _lines(context, 1));

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? context.look.pick : context.look.surface,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: selected ? context.look.accent : context.look.line)),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => onOpen(item),
      onLongPress: () => onMenu(item, context),
      child: Row(
        children: [
          const SizedBox(width: 12),
          const FileIcon(Kind.folder, size: 32),
          const SizedBox(width: 10),
          Expanded(child: _Names(item, showPath ? item.parent.name : '')),
          _Dots(item, onMenu),
        ],
      ),
    ),
  );
}

/// Only the picture.
class PhotoTile extends StatelessWidget {
  const PhotoTile(this.item, {super.key, required this.width, required this.onOpen, required this.onMenu});
  final FileItem item;
  final double width;
  final FileTap onOpen;
  final FileMenu onMenu;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: item.name,
    child: GestureDetector(
      onTap: () => onOpen(item),
      onLongPress: () => onMenu(item, context),
      child: ColoredBox(color: context.look.wash, child: FileThumb(item, width: width)),
    ),
  );
}

class FileCard extends StatelessWidget {
  const FileCard(this.item, {super.key, required this.width, required this.selected, required this.showPath, required this.onOpen, required this.onMenu});
  final FileItem item;
  final double width;
  final bool selected, showPath;
  final FileTap onOpen;
  final FileMenu onMenu;

  static double height(BuildContext context, double width) => 12 + (width - 12) * 3 / 4 + 8 + _lines(context, 2);

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? context.look.pick : context.look.surface,
    borderRadius: BorderRadius.circular(12),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => onOpen(item),
      onLongPress: () => onMenu(item, context),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: ColoredBox(color: context.look.wash, child: FileThumb(item, width: width - 12)),
              ),
            ),
            SizedBox(
              height: 8 + _lines(context, 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Padding(padding: const EdgeInsets.only(left: 4, top: 8), child: _Names(item, _detail(item, showPath)))),
                  SizedBox(width: 36, child: _Dots(item, onMenu)),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class FileRow extends StatelessWidget {
  const FileRow(this.item, {super.key, required this.selected, required this.showPath, required this.onOpen, required this.onMenu});
  final FileItem item;
  final bool selected, showPath;
  final FileTap onOpen;
  final FileMenu onMenu;

  static double height(BuildContext context) => 16 + _lines(context, 2);

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => onOpen(item),
    onLongPress: () => onMenu(item, context),
    child: Ink(
      decoration: BoxDecoration(
        color: selected ? context.look.pick : null,
        border: Border(bottom: BorderSide(color: context.look.line.withValues(alpha: 0.7))),
      ),
      child: Row(
        children: [
          const SizedBox(width: 24),
          FileIcon(item.kind, name: item.name, size: 32),
          const SizedBox(width: 12),
          Expanded(child: _Names(item, _detail(item, showPath))),
          _Dots(item, onMenu),
          const SizedBox(width: 14),
        ],
      ),
    ),
  );
}
