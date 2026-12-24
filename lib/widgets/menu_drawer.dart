import 'package:flutter/material.dart';

import '../actions.dart';
import '../files.dart';
import '../icons.dart';
import '../session.dart';
import '../theme.dart';
import '../words.dart';
import 'file_icon.dart';

/// The website's sidebar.
class MenuDrawer extends StatelessWidget {
  const MenuDrawer({super.key, this.collection, this.storage});

  /// What is open now.
  final Collection? collection;
  final String? storage;

  static const _icons = {
    Collection.recent: (Ph.clockCounterClockwise, Ph.clockCounterClockwiseFill),
    Collection.image: (Ph.image, Ph.imageFill),
    Collection.video: (Ph.filmStrip, Ph.filmStripFill),
    Collection.audio: (Ph.musicNotes, Ph.musicNotesFill),
    Collection.document: (Ph.fileText, Ph.fileTextFill),
  };

  @override
  Widget build(BuildContext context) {
    final session = context.session;
    final small = Theme.of(context).textTheme.bodySmall!;
    return Drawer(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 20, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => Navigator.of(context).popUntil((r) => r.isFirst && !r.willHandlePopInternally),
                  child: const Padding(padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4), child: Logo()),
                ),
              ),
              const SizedBox(height: 20),
              Expanded(
                // On a low screen everything scrolls, on others the last links are at the bottom.
                child: CustomScrollView(
                  slivers: [
                    SliverList.list(
                      children: [
                        for (final c in Collection.values)
                          _Link(
                            current: c == collection,
                            icon: c == collection ? _icons[c]!.$2 : _icons[c]!.$1,
                            label: c.label,
                            onTap: () => openCollection(context, c),
                          ),
                        Padding(padding: const EdgeInsets.fromLTRB(10, 24, 10, 6), child: Text(tr('Storage'), style: small.copyWith(fontSize: 13))),
                        for (final s in session.storages ?? const <Storage>[])
                          _Link(
                            current: s.name == storage,
                            icon: s.name == storage ? Ph.hardDriveFill : Ph.hardDrive,
                            label: s.name.toUpperCase(),
                            onTap: () => openStorage(context, s),
                            below: StorageBar(s),
                          ),
                      ],
                    ),
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 12),
                          _Link(
                            icon: context.isDark ? Ph.sun : Ph.moon,
                            label: context.isDark ? tr('Light mode') : tr('Dark mode'),
                            onTap: () => session.theme = context.isDark ? ThemeMode.light : ThemeMode.dark,
                          ),
                          _Link(icon: Ph.translate, label: session.otherLanguage, onTap: session.switchLanguage),
                          _Link(icon: Ph.signOut, label: tr('Log out'), onTap: () => logOut(context)),
                          // ponytail: room for the transfer card at its usual height, measure it if it ever grows.
                          if (TransferScope.watch(context).shown) SizedBox(height: MediaQuery.textScalerOf(context).scale(120)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({required this.icon, required this.label, required this.onTap, this.current = false, this.below});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool current;
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final color = current ? context.look.ink : context.look.ink.withValues(alpha: 0.8);
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Semantics(
        selected: current,
        button: true,
        child: Material(
          color: current ? context.look.ink.withValues(alpha: 0.07) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 10,
                children: [
                  Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icon, size: 18, color: color)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontWeight: current ? FontWeight.w600 : FontWeight.w400)),
                        ?below,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How full a storage is. Nothing when the server does not know.
class StorageBar extends StatelessWidget {
  const StorageBar(this.storage, {super.key});
  final Storage storage;

  @override
  Widget build(BuildContext context) {
    final s = storage;
    if (s.total == 0) return const SizedBox.shrink();
    final share = s.used / s.total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: share,
          minHeight: 4,
          borderRadius: BorderRadius.circular(2),
          color: share >= 0.9 ? context.look.danger : context.look.ink,
          backgroundColor: context.look.ink.withValues(alpha: 0.1),
        ),
        const SizedBox(height: 4),
        Text(tr('{} free of {}', [formatSize(s.total - s.used), formatSize(s.total)]), style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
