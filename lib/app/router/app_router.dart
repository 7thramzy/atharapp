import 'package:athaar/app/athaar_app_shell.dart';
import 'package:athaar/features/adhkar/presentation/adhkar_library_screen.dart';
import 'package:athaar/features/audio_capture/audio_capture_screen.dart';
import 'package:athaar/features/backup/presentation/backup_restore_screen.dart';
import 'package:athaar/features/home/presentation/home_screen.dart';
import 'package:athaar/features/mvp/presentation/mvp_screens.dart';
import 'package:athaar/features/notifications/presentation/notifications_screen.dart';
import 'package:athaar/features/notifications/presentation/admin_notifications_screen.dart';
import 'package:athaar/features/quran/presentation/hafs_mushaf_screen.dart';
import 'package:athaar/features/quran/presentation/downloaded_text_reader_screen.dart';
import 'package:athaar/features/quran/presentation/quran_reader_entry_screen.dart';
import 'package:athaar/features/downloads/presentation/downloads_screen.dart';
import 'package:athaar/features/quran/presentation/bookmarks_screen.dart';
import 'package:athaar/features/quran_study/presentation/quran_study_screen.dart';
import 'package:athaar/features/quran_study/presentation/tasmi_screen.dart';
import 'package:athaar/features/reminders/presentation/local_reminders_screen.dart';
import 'package:athaar/features/settings/presentation/about_screen.dart';
import 'package:athaar/features/settings/presentation/settings_screen.dart';
import 'package:athaar/features/sharing/presentation/ayah_share_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      ShellRoute(
        builder: (context, state, child) =>
            AthaarAppShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: '/',
            name: 'home',
            builder: (context, state) => const HomeScreen(),
          ),
          GoRoute(
            path: '/quran',
            name: 'quran',
            builder: (context, state) => const QuranReaderEntryScreen(),
            routes: [
              GoRoute(
                path: 'index',
                name: 'quran-index',
                builder: (context, state) => const QuranScreen(),
              ),
              GoRoute(
                path: 'mushaf',
                name: 'quran-mushaf-hafs',
                builder: (context, state) => HafsMushafScreen(
                  initialSurahNumber: int.tryParse(
                    state.uri.queryParameters['surah'] ?? '',
                  ),
                  initialAyahNumber: int.tryParse(
                    state.uri.queryParameters['ayah'] ?? '',
                  ),
                ),
              ),
              GoRoute(
                path: 'text',
                name: 'quran-downloaded-text',
                builder: (context, state) => DownloadedTextReaderScreen(
                  initialSurahNumber: int.tryParse(
                    state.uri.queryParameters['surah'] ?? '',
                  ),
                  initialAyahNumber: int.tryParse(
                    state.uri.queryParameters['ayah'] ?? '',
                  ),
                ),
              ),
              GoRoute(
                path: 'study/:surah/:ayah',
                name: 'quran-study-ayah',
                builder: (context, state) => QuranStudyScreen(
                  surahNumber:
                      int.tryParse(state.pathParameters['surah'] ?? '') ?? 1,
                  ayahNumber:
                      int.tryParse(state.pathParameters['ayah'] ?? '') ?? 1,
                  initialTab:
                      int.tryParse(state.uri.queryParameters['tab'] ?? '') ?? 0,
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/downloads',
            name: 'downloads',
            builder: (context, state) => const DownloadsScreen(),
          ),
          GoRoute(
            path: '/quran/bookmarks',
            name: 'quran-bookmarks',
            builder: (context, state) => const BookmarksScreen(),
          ),
          GoRoute(
            path: '/tasmi',
            name: 'tasmi',
            builder: (context, state) => TasmiScreen(
              surahNumber:
                  int.tryParse(state.uri.queryParameters['surah'] ?? '') ?? 1,
              initialAyah:
                  int.tryParse(state.uri.queryParameters['ayah'] ?? '') ?? 1,
              surahName:
                  state.uri.queryParameters['name'] ??
                  'السورة ${int.tryParse(state.uri.queryParameters['surah'] ?? '') ?? 1}',
            ),
          ),
          GoRoute(
            path: '/audio-capture',
            name: 'audio-capture',
            builder: (context, state) => const AudioCaptureScreen(),
          ),
          GoRoute(
            path: '/notifications',
            name: 'notifications',
            builder: (context, state) => const NotificationsScreen(),
          ),
          GoRoute(
            path: '/admin/notifications',
            name: 'admin-notifications',
            builder: (context, state) => const AdminNotificationsScreen(),
          ),
          GoRoute(
            path: '/reminders',
            name: 'reminders',
            builder: (context, state) => const LocalRemindersScreen(),
          ),
          GoRoute(
            path: '/share-ayah/:surah/:ayah',
            name: 'share-ayah',
            builder: (context, state) => AyahShareScreen(
              surahNumber:
                  int.tryParse(state.pathParameters['surah'] ?? '') ?? 1,
              ayahNumber: int.tryParse(state.pathParameters['ayah'] ?? '') ?? 1,
              initialTranslation: state.uri.queryParameters['translation'],
              initialTafsir: state.uri.queryParameters['tafsir'],
              initialSource: state.uri.queryParameters['source'],
            ),
          ),
          GoRoute(
            path: '/adhkar',
            name: 'adhkar',
            builder: (context, state) => const AdhkarLibraryScreen(),
          ),
          GoRoute(
            path: '/memorization',
            name: 'memorization',
            builder: (context, state) => const MemorizationScreen(),
          ),
          GoRoute(
            path: '/impact',
            name: 'impact',
            builder: (context, state) => const PersonalImpactScreen(),
          ),
          GoRoute(
            path: '/about',
            name: 'about',
            builder: (context, state) => const AboutScreen(),
          ),
          GoRoute(
            path: '/settings',
            name: 'settings',
            builder: (context, state) => const SettingsScreen(),
            routes: [
              GoRoute(
                path: 'backup',
                name: 'settings-backup',
                builder: (context, state) => const BackupRestoreScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});
