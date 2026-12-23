import 'package:flutter/material.dart';

import '../files.dart';
import '../icons.dart';
import '../theme.dart';

const _sheets = {'xls', 'xlsx', 'csv', 'ods'};

/// Icon and its colour in light and dark, as on the website.
(IconData, Color, Color) _lookOf(Kind kind, String ext) => switch (kind) {
  _ when ext == 'pdf' => (Ph.filePdf, const Color(0xffb92c2c), const Color(0xfff48f8f)),
  _ when _sheets.contains(ext) => (Ph.table, const Color(0xff1c7a43), const Color(0xff74cf98)),
  Kind.image => (Ph.image, const Color(0xff1c7a43), const Color(0xff74cf98)),
  Kind.video => (Ph.filmStrip, const Color(0xffbf4124), const Color(0xfff59a80)),
  Kind.audio => (Ph.musicNotes, const Color(0xffad2f6d), const Color(0xffee8fbd)),
  Kind.document => (Ph.fileText, const Color(0xff1f5fb8), const Color(0xff86b6f5)),
  Kind.archive => (Ph.fileZip, const Color(0xff8a6116), const Color(0xffdcb562)),
  Kind.code => (Ph.code, const Color(0xff17717a), const Color(0xff74cbd3)),
  _ => (Ph.file, const Color(0xff5f5f5f), const Color(0xffb5b5b5)),
};

class FileIcon extends StatelessWidget {
  const FileIcon(this.kind, {super.key, this.name = '', this.size = 40});
  final Kind kind;
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (kind == Kind.folder) return CustomPaint(size: Size.square(size), painter: const _FolderPainter());
    final (icon, light, dark) = _lookOf(kind, extOf(name));
    final color = context.isDark ? dark : light;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
      child: Icon(icon, size: size * 0.56, color: color),
    );
  }
}

class _FolderPainter extends CustomPainter {
  const _FolderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 32);
    final back = Path()
      ..moveTo(3, 8.5)
      ..arcToPoint(const Offset(5.5, 6), radius: const Radius.circular(2.5))
      ..lineTo(11.7, 6)
      ..arcToPoint(const Offset(13.5, 6.77), radius: const Radius.circular(2.5))
      ..lineTo(15.2, 8.5)
      ..lineTo(26.5, 8.5)
      ..arcToPoint(const Offset(29, 11), radius: const Radius.circular(2.5))
      ..lineTo(29, 24)
      ..lineTo(3, 24)
      ..close();
    canvas
      ..drawPath(back, Paint()..color = const Color(0xffe0a02c))
      ..drawRRect(RRect.fromLTRBR(3, 11.5, 29, 26.5, const Radius.circular(2.5)), Paint()..color = const Color(0xfff7c558));
  }

  @override
  bool shouldRepaint(_FolderPainter old) => false;
}

/// The barn and the name, same drawing as the website's logo.svg.
class Logo extends StatelessWidget {
  const Logo({super.key});

  @override
  Widget build(BuildContext context) => const Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 8,
    children: [
      CustomPaint(size: Size.square(26), painter: _LogoPainter()),
      Text('Lumbung', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.45)),
    ],
  );
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 28);
    final roof = Path()
      ..moveTo(14, 1.5)
      ..cubicTo(16.6, 7.2, 20.6, 10.5, 26.5, 12.3)
      ..lineTo(24.8, 16)
      ..lineTo(3.2, 16)
      ..lineTo(1.5, 12.3)
      ..cubicTo(7.4, 10.5, 11.4, 7.2, 14, 1.5)
      ..close();
    final house = Path()..addPolygon(const [Offset(5, 17.5), Offset(23, 17.5), Offset(20.8, 26), Offset(16.5, 26), Offset(16.5, 21), Offset(11.5, 21), Offset(11.5, 26), Offset(7.2, 26)], true);
    canvas
      ..drawPath(roof, Paint()..color = const Color(0xffe0a02c))
      ..drawPath(house, Paint()..color = const Color(0xffa8641c));
  }

  @override
  bool shouldRepaint(_LogoPainter old) => false;
}
