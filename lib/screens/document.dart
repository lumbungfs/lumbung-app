import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../actions.dart';
import '../files.dart';
import '../icons.dart';
import '../session.dart';
import '../transfers.dart';
import '../widgets/file_icon.dart';
import '../words.dart';

const _channel = MethodChannel('lumbung/files');
const _text = {'txt', 'md', 'csv', 'log', 'json', 'yml', 'yaml', 'xml', 'html', 'css', 'js', 'ts', 'tsx', 'jsx', 'svelte', 'py', 'go', 'sh', 'sql', 'ini', 'conf'};

bool isPdf(FileItem f) => extOf(f.name) == 'pdf';
bool isText(FileItem f) => _text.contains(extOf(f.name)) && f.size <= 5 * 1024 * 1024;

/// PDF and text, below the bar of the viewer.
class DocumentPage extends StatefulWidget {
  const DocumentPage(this.item, {super.key, required this.onZoom});
  final FileItem item;
  final void Function(bool zoomed) onZoom;

  @override
  State<DocumentPage> createState() => _DocumentPageState();
}

class _DocumentPageState extends State<DocumentPage> {
  final _progress = ValueNotifier<double?>(null);
  final _view = TransformationController();
  late final Future<Widget> _content = _load();

  @override
  void initState() {
    super.initState();
    _view.addListener(() => widget.onZoom(_view.value.getMaxScaleOnAxis() > 1.02));
  }

  @override
  void dispose() {
    _progress.dispose();
    _view.dispose();
    super.dispose();
  }

  Future<Widget> _load() async {
    final session = context.readSession;
    final file = await session.files.get(session.api!, widget.item, onProgress: (p) => mounted ? _progress.value = p : null);
    if (!isPdf(widget.item)) return _TextView(utf8.decode(await file.readAsBytes(), allowMalformed: true));
    final sizes = await _channel.invokeListMethod<double>('pdfSizes', file.path);
    return _PdfView(file, [for (var i = 0; i < sizes!.length; i += 2) sizes[i] / sizes[i + 1]]);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _content,
    builder: (context, content) {
      if (content.hasError) return OtherFile(widget.item, problem: tr('Could not show this file here.'));
      if (!content.hasData) return Center(child: ProgressRing(_progress));
      return InteractiveViewer(transformationController: _view, maxScale: 5, child: content.data!);
    },
  );
}

class _TextView extends StatelessWidget {
  _TextView(String text) : lines = const LineSplitter().convert(text);
  final List<String> lines;

  @override
  Widget build(BuildContext context) => SelectionArea(
    child: ListView.builder(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + MediaQuery.viewPaddingOf(context).bottom),
      itemCount: lines.length, // only the lines in view are laid out
      itemBuilder: (_, i) => Text(lines[i].isEmpty ? ' ' : lines[i], style: const TextStyle(fontFamily: 'monospace', fontSize: 13, height: 1.55, color: Color(0xffececec))),
    ),
  );
}

class _PdfView extends StatelessWidget {
  const _PdfView(this.file, this.shapes);
  final File file;

  /// Width divided by height of every page.
  final List<double> shapes;

  @override
  Widget build(BuildContext context) => ListView.separated(
    padding: EdgeInsets.fromLTRB(8, 4, 8, 24 + MediaQuery.viewPaddingOf(context).bottom),
    itemCount: shapes.length,
    separatorBuilder: (_, _) => const SizedBox(height: 8),
    itemBuilder: (_, i) => ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: AspectRatio(aspectRatio: shapes[i], child: ColoredBox(color: Colors.white, child: _PdfPage(file.path, i))),
    ),
  );
}

class _PdfPage extends StatefulWidget {
  const _PdfPage(this.path, this.index);
  final String path;
  final int index;

  @override
  State<_PdfPage> createState() => _PdfPageState();
}

class _PdfPageState extends State<_PdfPage> {
  Future<Uint8List?>? _picture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Sharper than the screen, so small print can be zoomed.
    final width = min(2000, MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context) * 1.5).round();
    _picture ??= _channel.invokeMethod<Uint8List>('pdfPage', {'path': widget.path, 'page': widget.index, 'width': width});
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _picture,
    builder: (_, picture) => picture.data == null ? const SizedBox.expand() : Image.memory(picture.data!, fit: BoxFit.fill, semanticLabel: tr('Page {}', [widget.index + 1])),
  );
}

/// A file the app cannot show, like Word, Excel or ZIP.
class OtherFile extends StatefulWidget {
  const OtherFile(this.item, {super.key, this.problem = ''});
  final FileItem item;
  final String problem;

  @override
  State<OtherFile> createState() => _OtherFileState();
}

class _OtherFileState extends State<OtherFile> {
  final _progress = ValueNotifier<double?>(null);
  bool _busy = false;
  late String _problem = widget.problem;

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  /// Fetches the file and hands it to another app.
  Future<void> _elsewhere() async {
    final session = context.readSession;
    setState(() => _busy = true);
    var problem = '';
    try {
      final file = await session.files.get(session.api!, widget.item, onProgress: (p) => mounted ? _progress.value = p : null);
      if (!mounted) return; // closed meanwhile
      if (!await Transfers.openInOtherApp(file.path)) problem = tr('No app on this phone can open this file.');
    } catch (_) {
      problem = tr('Could not load this file.');
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = problem;
    });
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.item;
    const white = Colors.white;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 72, 32, 48),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: FileIcon(f.kind, name: f.name, size: 72)),
              const SizedBox(height: 18),
              Text(f.name, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: white, fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text('${formatSize(f.size)} · ${formatDate(f.modified)}', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xffa3a3a3), fontSize: 13)),
              if (_problem.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 14), child: Text(_problem, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xffff9186)))),
              const SizedBox(height: 26),
              FilledButton.icon(
                onPressed: () => downloadItem(context, f),
                style: FilledButton.styleFrom(backgroundColor: const Color(0xffececec), foregroundColor: const Color(0xff1b1b1b), minimumSize: const Size.fromHeight(44)),
                icon: const Icon(Ph.downloadSimple, size: 18),
                label: Text(tr('Download')),
              ),
              const SizedBox(height: 6),
              OutlinedButton(
                onPressed: _busy ? null : _elsewhere,
                style: OutlinedButton.styleFrom(foregroundColor: white, side: const BorderSide(color: Color(0xff505050)), minimumSize: const Size.fromHeight(44)),
                child: _busy ? ProgressRing(_progress, size: 18) : Text(tr('Open with another app')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ProgressRing extends StatelessWidget {
  const ProgressRing(this.progress, {super.key, this.size = 30});
  final ValueNotifier<double?> progress;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: ValueListenableBuilder(valueListenable: progress, builder: (_, p, _) => CircularProgressIndicator(value: p, strokeWidth: size / 10, color: Colors.white)),
  );
}
