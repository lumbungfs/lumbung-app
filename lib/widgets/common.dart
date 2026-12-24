import 'package:flutter/material.dart';

import '../api.dart';
import '../icons.dart';
import '../session.dart';
import '../theme.dart';
import '../words.dart';

/// A button with only an icon. [label] is read aloud and shown on a long press.
class IconAction extends StatelessWidget {
  const IconAction(this.icon, this.label, {super.key, required this.onTap, this.color, this.on = false, this.size = 20});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;

  /// Shown as pressed in, like the current view.
  final bool on;
  final double size;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onTap,
    isSelected: on,
    tooltip: label,
    icon: Icon(icon, size: size),
    style: IconButton.styleFrom(
      fixedSize: const Size.square(40),
      minimumSize: const Size.square(40),
      padding: EdgeInsets.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      foregroundColor: color ?? (on ? context.look.ink : context.look.mute),
      backgroundColor: on ? context.look.hover : null,
    ),
  );
}

void say(BuildContext context, String message, {SnackBarAction? action}) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), action: action, persist: false));
}

/// Shows what went wrong, or the login page when the login is no longer accepted.
void sayError(BuildContext context, String what, Object e) {
  if (!context.mounted) return;
  if (e is ApiError && e.loggedOut) return context.readSession.expired();
  say(context, '$what: ${e is ApiError ? e.message : tr('Something went wrong')}');
}

/// One line in a menu.
class Choice<T> {
  const Choice(this.value, this.label, {this.icon, this.danger = false});
  final T value;
  final String label;
  final IconData? icon;
  final bool danger;
}

/// Opens a menu below [anchor], or above it near the end of the screen. The one that equals [current] gets a check mark.
Future<T?> openMenu<T>(BuildContext anchor, List<Choice<T>> choices, {T? current}) {
  final box = anchor.findRenderObject()! as RenderBox;
  final overlay = Navigator.of(anchor).overlay!.context.findRenderObject()! as RenderBox;
  final at = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
  final text = Theme.of(anchor).textTheme.titleMedium!.copyWith(fontWeight: FontWeight.w400);
  return showMenu<T>(
    context: anchor,
    position: RelativeRect.fromLTRB(at.left, at.bottom + 4, overlay.size.width - at.right, 0),
    constraints: const BoxConstraints(minWidth: 192),
    popUpAnimationStyle: const AnimationStyle(duration: Duration(milliseconds: 140), reverseDuration: Duration(milliseconds: 90)),
    items: [
      for (final c in choices)
        PopupMenuItem<T>(
          value: c.value,
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              if (c.icon != null) ...[Icon(c.icon, size: 18, color: c.danger ? anchor.look.danger : anchor.look.ink), const SizedBox(width: 10)],
              Expanded(child: Text(c.label, style: text.copyWith(color: c.danger ? anchor.look.danger : anchor.look.ink))),
              if (current != null && c.value == current) Icon(Ph.check, size: 16, color: anchor.look.ink),
            ],
          ),
        ),
    ],
  );
}

/// Asks for a name. Null when cancelled.
Future<String?> askName(BuildContext context, {required String title, required String value, required String ok, required String? Function(String) check}) =>
    showDialog<String>(context: context, builder: (_) => _NameDialog(title, value, ok, check));

class _NameDialog extends StatefulWidget {
  const _NameDialog(this.title, this.value, this.ok, this.check);
  final String title, value, ok;
  final String? Function(String) check;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _text = TextEditingController(text: widget.value);
  String? _problem;

  @override
  void initState() {
    super.initState();
    final dot = widget.value.lastIndexOf('.');
    _text.selection = TextSelection(baseOffset: 0, extentOffset: dot > 0 ? dot : widget.value.length); // leave the extension alone
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() {
    final name = _text.text.trim();
    final problem = widget.check(name);
    if (problem == null) return Navigator.pop(context, name);
    setState(() => _problem = problem);
  }

  @override
  Widget build(BuildContext context) => Box(
    title: widget.title,
    body: Padding(
      padding: const EdgeInsets.only(top: 16),
      child: TextField(
        controller: _text,
        autofocus: true,
        autocorrect: false,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _done(),
        decoration: InputDecoration(errorText: _problem),
      ),
    ),
    actions: [
      OutlinedButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
      FilledButton(onPressed: _done, child: Text(widget.ok)),
    ],
  );
}

/// A yes or no question. Closing it means no.
Future<bool> confirm(BuildContext context, {required String title, required String message, required String ok, String? cancel, bool danger = false}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => Box(
        title: title,
        body: Padding(padding: const EdgeInsets.only(top: 8), child: Text(message, style: TextStyle(color: context.look.mute))),
        actions: [
          OutlinedButton(onPressed: () => Navigator.pop(context, false), child: Text(cancel ?? tr('Cancel'))),
          FilledButton(
            style: danger ? FilledButton.styleFrom(backgroundColor: const Color(0xffc22a1f), foregroundColor: Colors.white) : null,
            onPressed: () => Navigator.pop(context, true),
            child: Text(ok),
          ),
        ],
      ),
    ) ??
    false;

class Box extends StatelessWidget {
  const Box({super.key, required this.title, required this.body, required this.actions});
  final String title;
  final Widget body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Dialog(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, maxLines: 4, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleLarge),
          Flexible(child: SingleChildScrollView(child: body)),
          const SizedBox(height: 20),
          Row(mainAxisAlignment: MainAxisAlignment.end, spacing: 8, children: actions),
        ],
      ),
    ),
  );
}

/// In the middle of an empty or broken page.
class Message extends StatelessWidget {
  const Message(this.title, {super.key, this.text = '', this.retry});
  final String title;
  final String text;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(32, 72, 32, 96),
    child: Column(
      children: [
        Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium!.copyWith(fontSize: 15)),
        if (text.isNotEmpty) ...[const SizedBox(height: 4), Text(text, textAlign: TextAlign.center, style: TextStyle(color: context.look.mute))],
        if (retry != null) ...[const SizedBox(height: 20), FilledButton(onPressed: retry, child: Text(tr('Try again')))],
      ],
    ),
  );
}

/// The message for a list that cannot be loaded, in the words of the website.
class LoadError extends StatelessWidget {
  const LoadError(this.error, {super.key, required this.retry});
  final Object error;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) {
    final e = error;
    final what = e is ApiError ? e.message : tr('The answer of the server makes no sense');
    return e is ApiError && e.isDown
        ? Message(tr('Cannot open your files'), text: tr('{}. Please check your server. Make sure it is on and has internet, then try again.', [what]), retry: retry)
        : Message(tr('Something went wrong'), text: '$what.', retry: retry);
  }
}
