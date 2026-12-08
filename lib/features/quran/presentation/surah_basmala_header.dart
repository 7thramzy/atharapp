import 'package:material_ui/material_ui.dart';

/// Displays the opening basmala as a separate surah heading.
///
/// Al-Fatihah keeps its basmala within its canonical ayah numbering, while
/// At-Tawbah has no opening basmala. All other surahs display this heading
/// separately from the canonical ayah text.
class SurahBasmalaHeader extends StatelessWidget {
  const SurahBasmalaHeader({super.key});

  static const text = 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ';

  static bool shouldDisplay(int surahNumber) =>
      surahNumber >= 1 &&
      surahNumber <= 114 &&
      surahNumber != 1 &&
      surahNumber != 9;

  /// Removes a basmala prefix from the displayed first ayah only.
  ///
  /// Tanzil Uthmani writes alif wasla (ٱ) in places where the display heading
  /// uses ordinary alif (ا). Match that orthographic difference without
  /// changing the canonical stored ayah, then slice the original string so
  /// every remaining Quran character is preserved exactly.
  static String displayAyahText({
    required int surahNumber,
    required int ayahNumber,
    required String text,
  }) {
    if (!shouldDisplay(surahNumber) || ayahNumber != 1) return text;

    final normalizedBasmala = SurahBasmalaHeader.text.replaceAll('ٱ', 'ا');
    final matchedPrefix = StringBuffer();
    var consumed = 0;

    while (consumed < text.length &&
        matchedPrefix.length < normalizedBasmala.length) {
      final character = text[consumed];
      matchedPrefix.write(character == 'ٱ' ? 'ا' : character);
      consumed++;
    }

    if (matchedPrefix.toString() != normalizedBasmala) return text;
    return text.substring(consumed).trimLeft();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Center(
        child: Text(
          text,
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(height: 2, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
