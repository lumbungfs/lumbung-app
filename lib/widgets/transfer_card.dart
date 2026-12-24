import 'package:flutter/material.dart';

import '../actions.dart';
import '../icons.dart';
import '../theme.dart';
import '../transfers.dart';
import '../words.dart';

/// Floats at the bottom of every page while something is uploaded or downloaded, or when it failed.
class WithTransferCard extends StatelessWidget {
  const WithTransferCard({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      child,
      Positioned(
        left: 16,
        right: 16,
        bottom: 16 + MediaQuery.viewPaddingOf(context).bottom,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 160),
          child: switch (TransferScope.watch(context)) {
            final t when t.shown => _Card(t),
            _ => const SizedBox.shrink(),
          },
        ),
      ),
    ],
  );
}

class _Card extends StatelessWidget {
  const _Card(this.transfers);
  final Transfers transfers;

  @override
  Widget build(BuildContext context) {
    final look = context.look;
    final text = Theme.of(context).textTheme;
    final now = transfers.all.where((t) => t.open).firstOrNull;
    final waiting = transfers.all.where((t) => t.open).length - 1;
    final failed = transfers.failed;
    return Material(
      color: look.surface,
      elevation: 8,
      shadowColor: Colors.black38,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: look.line)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: now != null
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    spacing: 10,
                    children: [
                      Icon(now.isUpload ? Ph.uploadSimple : Ph.downloadSimple, size: 18, color: look.mute),
                      Expanded(child: Text(now.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleMedium)),
                      Text('${(now.progress * 100).floor()}%', style: TextStyle(color: look.mute, fontFeatures: const [FontFeature.tabularFigures()])),
                    ],
                  ),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(value: now.progress, minHeight: 4, borderRadius: BorderRadius.circular(2), backgroundColor: look.hover),
                  if (waiting > 0) Padding(padding: const EdgeInsets.only(top: 8), child: Text(tr('{} more waiting', [waiting]), style: text.bodySmall)),
                ],
              )
            : Row(
                spacing: 6,
                children: [
                  Expanded(
                    child: Text(
                      tr(failed.first.isUpload ? 'Not uploaded: {} ({})' : 'Not downloaded: {} ({})', [failed.first.name, failed.first.problem]) + (failed.length > 1 ? tr(' and {} more', [failed.length - 1]) : ''),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: look.danger),
                    ),
                  ),
                  TextButton(onPressed: transfers.again, child: Text(tr('Try again'))),
                  // No tooltip here: this card is above the pages, where tooltips do not work.
                  Semantics(label: tr('Dismiss'), child: IconButton(onPressed: transfers.clear, icon: const Icon(Ph.x, size: 18))),
                ],
              ),
      ),
    );
  }
}
