import 'dart:math' as math;
import 'dart:ui' as ui;

import 'share_card_file_stub.dart'
    if (dart.library.io) 'share_card_file_io.dart'
    if (dart.library.html) 'share_card_file_web.dart'
    as platform;

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

enum ShareCardTheme { emerald, parchment, midnight }

class AthaarShareCardService {
  const AthaarShareCardService();

  Future<XFile> render({
    required String title,
    required String body,
    String? subtitle,
    String? reciter,
    String? source,
    String? translationSource,
    String footer = 'أثَر · رفقةٌ تعين على الخير',
    ShareCardTheme theme = ShareCardTheme.emerald,
  }) async {
    const width = 1080.0;
    final palette = _palette(theme);
    final titlePainter = _textPainter(
      title,
      fontSize: 48,
      color: palette.accent,
      weight: FontWeight.w700,
      maxWidth: 860,
    );
    final metadata = <String>[
      if (subtitle != null && subtitle.trim().isNotEmpty) subtitle.trim(),
      if (reciter != null && reciter.trim().isNotEmpty)
        'القارئ: ' + reciter.trim(),
      if (source != null && source.trim().isNotEmpty)
        'مصدر النص: ' + source.trim(),
      if (translationSource != null && translationSource.trim().isNotEmpty)
        'مصدر الترجمة / التفسير: ' + translationSource.trim(),
    ].join('\n');
    final metadataPainter = _textPainter(
      metadata,
      fontSize: 30,
      color: palette.secondaryText,
      maxWidth: 820,
    );
    final bodyPainter = _textPainter(
      body,
      fontSize: 52,
      color: palette.primaryText,
      maxWidth: 820,
      lineHeight: 1.85,
    );
    final footerPainter = _textPainter(
      footer,
      fontSize: 27,
      color: palette.accent,
      maxWidth: 860,
    );

    // Measure every text block before drawing. No maxLines/ellipsis is used:
    // long ayat, diacritics, translation and tafsir remain present in the PNG.
    const titleTop = 150.0;
    const metadataGap = 28.0;
    const bodyGap = 78.0;
    final metadataTop = titleTop + titlePainter.height + metadataGap;
    final bodyTop = metadataTop + metadataPainter.height + bodyGap;
    final footerHeight = math.max(70.0, footerPainter.height + 28).toDouble();
    final height = math.max(
      1350.0,
      bodyTop + bodyPainter.height + footerHeight + 230,
    ).toDouble();

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width, height));
    final background = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: palette.gradient,
      ).createShader(Rect.fromLTWH(0, 0, width, height));
    canvas.drawRect(Rect.fromLTWH(0, 0, width, height), background);

    final ornament = Paint()
      ..color = palette.ornament
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(const Offset(920, 160), 150, ornament);
    canvas.drawCircle(const Offset(920, 160), 180, ornament);
    canvas.drawCircle(Offset(160, height - 170), 190, ornament);
    canvas.drawCircle(Offset(160, height - 170), 220, ornament);

    final frame = Paint()
      ..color = palette.frame
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(42, 42, width - 84, height - 84),
        const Radius.circular(34),
      ),
      frame,
    );

    titlePainter.paint(
      canvas,
      Offset((width - titlePainter.width) / 2, titleTop),
    );
    if (metadata.isNotEmpty) {
      metadataPainter.paint(
        canvas,
        Offset((width - metadataPainter.width) / 2, metadataTop),
      );
    }
    bodyPainter.paint(
      canvas,
      Offset((width - bodyPainter.width) / 2, bodyTop),
    );

    final footerY = height - 160;
    final dividerPaint = Paint()
      ..color = palette.frame
      ..strokeWidth = 2;
    canvas.drawLine(Offset(330, footerY), Offset(750, footerY), dividerPaint);
    footerPainter.paint(
      canvas,
      Offset((width - footerPainter.width) / 2, footerY + 24),
    );

    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(width.toInt(), height.ceil());
      try {
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        if (bytes == null) {
          throw StateError('Could not encode share card image.');
        }
        final fileName =
            'athaar-share-' + DateTime.now().microsecondsSinceEpoch.toString() + '.png';
        return platform.createShareCardFile(
          bytes.buffer.asUint8List(),
          fileName,
        );
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }

  TextPainter _textPainter(
    String text, {
    required double fontSize,
    required Color color,
    required double maxWidth,
    FontWeight weight = FontWeight.w500,
    double lineHeight = 1.5,
  }) {
    return TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'serif',
          fontSize: fontSize,
          color: color,
          fontWeight: weight,
          height: lineHeight,
        ),
      ),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
    )..layout(maxWidth: maxWidth);
  }

  _ShareCardPalette _palette(ShareCardTheme theme) => switch (theme) {
    ShareCardTheme.emerald => const _ShareCardPalette(
      gradient: [Color(0xFF0D2928), Color(0xFF17483F), Color(0xFF0A2223)],
      primaryText: Color(0xFFFFFDF6),
      secondaryText: Color(0xFFC8D9D0),
      accent: Color(0xFFE5D2A2),
      ornament: Color(0x33D7BD83),
      frame: Color(0x99D7BD83),
    ),
    ShareCardTheme.parchment => const _ShareCardPalette(
      gradient: [Color(0xFFF6EBD2), Color(0xFFE8D6B3), Color(0xFFD8C39A)],
      primaryText: Color(0xFF302719),
      secondaryText: Color(0xFF66543B),
      accent: Color(0xFF75552A),
      ornament: Color(0x3375552A),
      frame: Color(0x9975552A),
    ),
    ShareCardTheme.midnight => const _ShareCardPalette(
      gradient: [Color(0xFF111827), Color(0xFF252B45), Color(0xFF101522)],
      primaryText: Color(0xFFF7F4EC),
      secondaryText: Color(0xFFC8CBD8),
      accent: Color(0xFFE8C98A),
      ornament: Color(0x33E8C98A),
      frame: Color(0x99E8C98A),
    ),
  };

  Future<void> share({
    required String title,
    required String body,
    String? subtitle,
    String? reciter,
    String? source,
    String? translationSource,
    String footer = 'أثَر · رفقةٌ تعين على الخير',
    ShareCardTheme theme = ShareCardTheme.emerald,
  }) async {
    final file = await render(
      title: title,
      body: body,
      subtitle: subtitle,
      reciter: reciter,
      source: source,
      translationSource: translationSource,
      footer: footer,
      theme: theme,
    );
    await shareFile(title: title, file: file);
  }

  Future<void> shareFile({
    required String title,
    required XFile file,
  }) async {
    await SharePlus.instance.share(
      ShareParams(title: title, files: [file], fileNameOverrides: [file.name]),
    );
  }
}

class _ShareCardPalette {
  const _ShareCardPalette({
    required this.gradient,
    required this.primaryText,
    required this.secondaryText,
    required this.accent,
    required this.ornament,
    required this.frame,
  });

  final List<Color> gradient;
  final Color primaryText;
  final Color secondaryText;
  final Color accent;
  final Color ornament;
  final Color frame;
}
