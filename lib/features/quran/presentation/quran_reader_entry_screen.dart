/// The Quran entry is intentionally stable: always open the bundled,
/// offline 604-page Tanzil/Amiri reader. The reader itself restores position.
class QuranReaderEntryScreen extends StatelessWidget {
  const QuranReaderEntryScreen({super.key});

  @override
  Widget build(BuildContext context) => const HafsMushafScreen();
}
