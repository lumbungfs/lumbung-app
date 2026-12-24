import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../actions.dart';
import '../cache.dart';
import '../file_list.dart';
import '../files.dart';
import '../icons.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/file_icon.dart';
import '../words.dart';
import 'document.dart';

class ViewerRoute extends PageRouteBuilder<void> {
  ViewerRoute(FileItem first, FileListModel list)
    : super(
        opaque: false, // the list shows behind it while it is dragged away
        transitionDuration: const Duration(milliseconds: 180),
        reverseTransitionDuration: const Duration(milliseconds: 150),
        pageBuilder: (context, _, _) => MediaQuery(
          // Android calls 8 pixels a swipe already, too few for the second finger of a pinch to land in time.
          data: MediaQuery.of(context).copyWith(gestureSettings: const DeviceGestureSettings(touchSlop: kTouchSlop)),
          child: Theme(data: _dark, child: ViewerScreen(first, list)), // dark, like on the website
        ),
        transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
      );
}

final _dark = themeFor(Brightness.dark);

/// Any file, full screen. Swipe for the next one, drag down to close.
class ViewerScreen extends StatefulWidget {
  const ViewerScreen(this.first, this.list, {super.key});
  final FileItem first;
  final FileListModel list;

  @override
  State<ViewerScreen> createState() => _ViewerScreenState();
}

class _ViewerScreenState extends State<ViewerScreen> {
  // Only grows, so the picture in view never jumps when the list below it changes.
  late final List<FileItem> _files = (widget.list.items ?? [widget.first]).where((f) => !f.isFolder).toList();
  late int _at = _files.indexWhere((f) => f.id == widget.first.id);
  late final _pages = PageController(initialPage: _at);
  bool _bars = true;
  bool _zoomed = false;
  int _fingers = 0;
  bool _pinching = false;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    widget.list.addListener(_grow);
    _nearEnd();
  }

  @override
  void dispose() {
    widget.list.removeListener(_grow);
    _pages.dispose();
    super.dispose();
  }

  void _nearEnd() {
    if (_at >= _files.length - 5) widget.list.more();
  }

  void _grow() {
    final have = {for (final f in _files) f.id};
    final fresh = [for (final f in widget.list.items ?? const <FileItem>[]) if (!f.isFolder && !have.contains(f.id)) f];
    if (fresh.isNotEmpty) setState(() => _files.addAll(fresh));
  }

  /// Swiping and closing would win from the zoom, so they stop from the second finger until all are lifted.
  void _finger(int change) {
    _fingers += change;
    final pinching = _fingers > 0 && (_pinching || _fingers > 1 && !_closing);
    if (pinching != _pinching) setState(() => _pinching = pinching);
  }

  @override
  Widget build(BuildContext context) {
    final f = _files[_at];
    const white = Color(0xccffffff);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: Colors.transparent, systemNavigationBarContrastEnforced: false),
      child: Dismissible(
        key: const ValueKey('viewer'),
        direction: _zoomed || _pinching ? DismissDirection.none : DismissDirection.down,
        dismissThresholds: const {DismissDirection.down: 0.2}, // of the screen, when it is not flicked
        onUpdate: (d) => _closing = d.progress > 0,
        onDismissed: (_) => Navigator.pop(context),
        child: Scaffold(
          backgroundColor: const Color(0xff161616),
          body: Listener(
            onPointerDown: (_) => _finger(1),
            onPointerUp: (_) => _finger(-1),
            onPointerCancel: (_) => _finger(-1),
            child: Stack(
              children: [
                PageView.builder(
                  controller: _pages,
                  physics: _zoomed || _pinching ? const NeverScrollableScrollPhysics() : null,
                  itemCount: _files.length,
                  onPageChanged: (i) {
                    setState(() {
                      _at = i;
                      _bars = true;
                    });
                    _nearEnd();
                  },
                  itemBuilder: (_, i) {
                    final item = _files[i];
                    void tap() => setState(() => _bars = !_bars);
                    void zoom(bool z) => z == _zoomed ? null : setState(() => _zoomed = z);
                    final key = ValueKey(item.id);
                    if (item.kind == Kind.image && extOf(item.name) != 'svg') return _Photo(item, key: key, onTap: tap, onZoom: zoom);
                    if (item.kind == Kind.video || item.kind == Kind.audio) return _Player(item, key: key, current: i == _at, bars: _bars, onTap: tap);
                    return Padding(
                      key: key,
                      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 56),
                      child: isPdf(item) || isText(item) ? DocumentPage(item, onZoom: zoom) : OtherFile(item),
                    );
                  },
                ),
                IgnorePointer(
                  ignoring: !_bars,
                  child: AnimatedOpacity(
                    opacity: _bars ? 1 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: Container(
                      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xb3000000), Color(0x00000000)])),
                      padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 8, 8, 20),
                      child: Row(
                        children: [
                          Expanded(child: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500))),
                          IconAction(Ph.downloadSimple, tr('Download'), color: white, onTap: () => downloadItem(context, f)),
                          const SizedBox(width: 4),
                          IconAction(Ph.x, tr('Close'), color: white, onTap: () => Navigator.pop(context)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Photo extends StatefulWidget {
  const _Photo(this.item, {super.key, required this.onTap, required this.onZoom});
  final FileItem item;
  final VoidCallback onTap;
  final void Function(bool zoomed) onZoom;

  @override
  State<_Photo> createState() => _PhotoState();
}

class _PhotoState extends State<_Photo> with SingleTickerProviderStateMixin {
  final _view = TransformationController();
  late final AnimationController _glide = AnimationController(vsync: this, duration: const Duration(milliseconds: 200))
    ..addListener(() => _view.value = _path!.transform(Curves.easeOut.transform(_glide.value)));
  Matrix4Tween? _path;
  Offset _at = Offset.zero;

  @override
  void initState() {
    super.initState();
    _view.addListener(() => widget.onZoom(_view.value.getMaxScaleOnAxis() > 1.02));
  }

  @override
  void dispose() {
    _glide.dispose();
    _view.dispose();
    super.dispose();
  }

  void _doubleTap() {
    const zoom = 2.5;
    final target = _view.value.getMaxScaleOnAxis() > 1.02
        ? Matrix4.identity()
        : (Matrix4.identity()
            ..translateByDouble(-_at.dx * (zoom - 1), -_at.dy * (zoom - 1), 0, 1)
            ..scaleByDouble(zoom, zoom, 1, 1));
    _path = Matrix4Tween(begin: _view.value, end: target);
    _glide.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final session = context.readSession;
    if (session.api == null) return const SizedBox.shrink();
    final screen = MediaQuery.sizeOf(context) * MediaQuery.devicePixelRatioOf(context);
    return GestureDetector(
      onTap: widget.onTap,
      onDoubleTapDown: (d) => _at = d.localPosition,
      onDoubleTap: _doubleTap,
      child: InteractiveViewer(
        transformationController: _view,
        maxScale: 6,
        child: SizedBox.expand(
          child: Image(
            image: ResizeImage(
              ServerImage(widget.item, api: session.api!, cache: session.files, thumb: false),
              width: (screen.width * 2).round(), // sharp when zoomed in, without a 48 MB picture in memory
              policy: ResizeImagePolicy.fit,
            ),
            fit: BoxFit.contain,
            semanticLabel: widget.item.name,
            frameBuilder: (_, child, frame, now) => now || frame != null ? child : const Center(child: SizedBox.square(dimension: 30, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))),
            errorBuilder: (_, _, _) => OtherFile(widget.item, problem: tr('Could not play or show this file here.')),
          ),
        ),
      ),
    );
  }
}

/// Video and music.
class _Player extends StatefulWidget {
  const _Player(this.item, {super.key, required this.current, required this.bars, required this.onTap});
  final FileItem item;

  /// Only the page in view plays.
  final bool current;
  final bool bars;
  final VoidCallback onTap;

  @override
  State<_Player> createState() => _PlayerState();
}

class _PlayerState extends State<_Player> {
  VideoPlayerController? _video;
  bool _broken = false;

  @override
  void initState() {
    super.initState();
    if (widget.current) _start();
  }

  @override
  void didUpdateWidget(_Player old) {
    super.didUpdateWidget(old);
    if (widget.current == old.current) return;
    if (widget.current && _video == null) {
      _start();
    } else if (!widget.current) {
      _video?.pause();
    }
  }

  Future<void> _start() async {
    final api = context.readSession.api;
    if (api == null) return;
    final video = _video = VideoPlayerController.networkUrl(api.fileUrl(widget.item), httpHeaders: api.headers);
    try {
      await video.initialize();
      if (!mounted) return;
      setState(() {});
      if (widget.current) await video.play();
    } catch (_) {
      if (mounted) setState(() => _broken = true);
    }
  }

  @override
  void dispose() {
    _video?.dispose();
    super.dispose();
  }

  static String _clock(Duration d) => '${d.inHours > 0 ? '${d.inHours}:' : ''}${'${d.inMinutes % 60}'.padLeft(d.inHours > 0 ? 2 : 1, '0')}:${'${d.inSeconds % 60}'.padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final video = _video;
    if (_broken) return OtherFile(widget.item, problem: tr('Could not play or show this file here.'));
    if (video == null || !video.value.isInitialized) {
      return const Center(child: SizedBox.square(dimension: 30, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white)));
    }
    final isVideo = widget.item.kind == Kind.video;
    final show = widget.bars || !isVideo;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (isVideo) Center(child: AspectRatio(aspectRatio: video.value.aspectRatio, child: VideoPlayer(video))) else const FileIcon(Kind.audio, size: 120),
          IgnorePointer(
            ignoring: !show,
            child: AnimatedOpacity(
              opacity: show ? 1 : 0,
              duration: const Duration(milliseconds: 150),
              child: ValueListenableBuilder(
                valueListenable: video,
                builder: (context, v, _) => Stack(
                  alignment: Alignment.center,
                  children: [
                    if (isVideo) _button(v, video),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Color(0xb3000000), Color(0x00000000)])),
                        padding: EdgeInsets.fromLTRB(18, 28, 18, 14 + MediaQuery.paddingOf(context).bottom),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!isVideo) Padding(padding: const EdgeInsets.only(bottom: 20), child: _button(v, video)),
                            Row(
                              children: [
                                Text(_clock(v.position), style: _small),
                                Expanded(
                                  child: Slider(
                                    value: v.position.inMilliseconds.clamp(0, v.duration.inMilliseconds).toDouble(),
                                    max: v.duration.inMilliseconds.toDouble().clamp(1, double.infinity),
                                    activeColor: Colors.white,
                                    inactiveColor: const Color(0x4dffffff),
                                    onChanged: (ms) => video.seekTo(Duration(milliseconds: ms.round())),
                                  ),
                                ),
                                Text(_clock(v.duration), style: _small),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static const _small = TextStyle(color: Colors.white, fontSize: 13, fontFeatures: [FontFeature.tabularFigures()]);

  Widget _button(VideoPlayerValue v, VideoPlayerController video) => IconButton(
    onPressed: () => v.isPlaying ? video.pause() : video.play(),
    tooltip: v.isPlaying ? tr('Pause') : tr('Play'),
    style: IconButton.styleFrom(backgroundColor: const Color(0x80000000), fixedSize: const Size.square(64), shape: const CircleBorder()),
    icon: Icon(v.isPlaying ? Ph.pauseFill : Ph.playFill, size: 30, color: Colors.white),
  );
}
