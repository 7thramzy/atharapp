import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

class LocalSettings extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  TextColumn get locale => text().withDefault(const Constant('ar'))();
  TextColumn get themeMode => text().withDefault(const Constant('system'))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  @override
  Set<Column> get primaryKey => {id};
}

class ReadingPositions extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  IntColumn get surahNumber => integer().withDefault(const Constant(1))();
  IntColumn get ayahNumber => integer().withDefault(const Constant(1))();
  TextColumn get readingMode => text().withDefault(const Constant('surah'))();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  @override
  Set<Column> get primaryKey => {id};
}

class AppMetadata extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(tables: [LocalSettings, ReadingPositions, AppMetadata])
class AppDatabase extends _$AppDatabase {
  AppDatabase()
    : super(
        driftDatabase(
          name: 'athaar',
          web: DriftWebOptions(
            sqlite3Wasm: Uri.parse('sqlite3.wasm'),
            driftWorker: Uri.parse('drift_worker.js'),
          ),
        ),
      );
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await migrator.createAll();
      await _createFeatureTables();
      await _createRecitationTables();
    },
    onUpgrade: (migrator, from, to) async {
      if (from < 2) {
        await _createFeatureTables();
      }
      if (from < 3) {
        await _createEngagementTables();
      }
      if (from < 4) {
        await _migrateActivityEventsForTasmi();
      }
      if (from < 5) {
        await _createRecitationTables();
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  Future<void> _createFeatureTables() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS quran_content_manifest (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        source TEXT NOT NULL,
        source_url TEXT NOT NULL,
        edition TEXT NOT NULL,
        version TEXT NOT NULL,
        sha256 TEXT NOT NULL,
        license_notice TEXT NOT NULL,
        imported_at TEXT NOT NULL,
        surah_count INTEGER NOT NULL,
        ayah_count INTEGER NOT NULL
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS quran_surahs (
        surah_number INTEGER PRIMARY KEY CHECK (surah_number BETWEEN 1 AND 114),
        name_arabic TEXT NOT NULL,
        name_transliteration TEXT NOT NULL,
        ayah_count INTEGER NOT NULL CHECK (ayah_count > 0)
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS quran_ayahs (
        surah_number INTEGER NOT NULL,
        ayah_number INTEGER NOT NULL CHECK (ayah_number > 0),
        text_uthmani TEXT NOT NULL,
        normalized_text TEXT NOT NULL,
        juz_number INTEGER,
        page_number INTEGER,
        PRIMARY KEY (surah_number, ayah_number),
        FOREIGN KEY (surah_number) REFERENCES quran_surahs(surah_number) ON DELETE CASCADE
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS quran_bookmarks (
        id TEXT PRIMARY KEY,
        surah_number INTEGER NOT NULL,
        ayah_number INTEGER NOT NULL,
        created_at TEXT NOT NULL,
        UNIQUE (surah_number, ayah_number)
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS quran_notes (
        id TEXT PRIMARY KEY,
        surah_number INTEGER NOT NULL,
        ayah_number INTEGER NOT NULL,
        note TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS adhkar_categories (
        id TEXT PRIMARY KEY,
        name_ar TEXT NOT NULL,
        name_en TEXT NOT NULL
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS adhkar_items (
        id TEXT PRIMARY KEY,
        category_id TEXT NOT NULL,
        text_ar TEXT NOT NULL,
        target_count INTEGER NOT NULL CHECK (target_count > 0),
        source_reference TEXT NOT NULL,
        source_verified INTEGER NOT NULL DEFAULT 0 CHECK (source_verified IN (0, 1)),
        created_at TEXT NOT NULL,
        FOREIGN KEY (category_id) REFERENCES adhkar_categories(id) ON DELETE CASCADE
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS adhkar_progress (
        item_id TEXT NOT NULL,
        local_date TEXT NOT NULL,
        count INTEGER NOT NULL DEFAULT 0 CHECK (count >= 0),
        updated_at TEXT NOT NULL,
        PRIMARY KEY (item_id, local_date),
        FOREIGN KEY (item_id) REFERENCES adhkar_items(id) ON DELETE CASCADE
      )
    ''');
    await _createEngagementTables();
    await customStatement('''
      CREATE TABLE IF NOT EXISTS memorization_progress (
        surah_number INTEGER NOT NULL,
        ayah_number INTEGER NOT NULL,
        status TEXT NOT NULL CHECK (status IN ('not_started', 'learning', 'needs_revision', 'stable')),
        updated_at TEXT NOT NULL,
        PRIMARY KEY (surah_number, ayah_number)
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS memorization_sessions (
        id TEXT PRIMARY KEY,
        surah_number INTEGER NOT NULL,
        start_ayah INTEGER NOT NULL,
        end_ayah INTEGER NOT NULL,
        outcome TEXT NOT NULL CHECK (outcome IN ('learning', 'needs_revision', 'stable')),
        notes TEXT NOT NULL DEFAULT '',
        started_at TEXT NOT NULL,
        completed_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createEngagementTables() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS adhkar_item_metadata (
        item_id TEXT PRIMARY KEY,
        source_dataset TEXT NOT NULL DEFAULT 'manual',
        source_version TEXT NOT NULL DEFAULT 'local',
        sort_order INTEGER NOT NULL DEFAULT 0,
        is_favorite INTEGER NOT NULL DEFAULT 0 CHECK (is_favorite IN (0, 1)),
        review_status TEXT NOT NULL DEFAULT 'unreviewed' CHECK (review_status IN ('unreviewed', 'reviewed', 'excluded')),
        FOREIGN KEY (item_id) REFERENCES adhkar_items(id) ON DELETE CASCADE
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS activity_events (
        event_id TEXT PRIMARY KEY,
        event_type TEXT NOT NULL CHECK (event_type IN ('reading_completed', 'memorization_session_recorded', 'tasmi_session_recorded')),
        reference TEXT NOT NULL,
        points INTEGER NOT NULL CHECK (points >= 0),
        created_at TEXT NOT NULL
      )
    ''');
  }

  /// Rebuilds the custom activity ledger because SQLite cannot alter a CHECK
  /// constraint in place. The copy/drop/rename sequence runs in Drift's
  /// upgrade transaction, so a failed copy leaves the v3 table untouched.
  Future<void> _migrateActivityEventsForTasmi() async {
    await customStatement('''
      CREATE TABLE activity_events_v4 (
        event_id TEXT PRIMARY KEY,
        event_type TEXT NOT NULL CHECK (event_type IN ('reading_completed', 'memorization_session_recorded', 'tasmi_session_recorded')),
        reference TEXT NOT NULL,
        points INTEGER NOT NULL CHECK (points >= 0),
        created_at TEXT NOT NULL
      )
    ''');
    await customStatement('''
      INSERT INTO activity_events_v4 (event_id, event_type, reference, points, created_at)
      SELECT event_id, event_type, reference, points, created_at
      FROM activity_events
    ''');
    await customStatement('DROP TABLE activity_events');
    await customStatement(
      'ALTER TABLE activity_events_v4 RENAME TO activity_events',
    );
  }


  Future<void> _createRecitationTables() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS recitation_sessions (
        session_id TEXT PRIMARY KEY,
        surah_number INTEGER NOT NULL CHECK (surah_number BETWEEN 1 AND 114),
        start_ayah INTEGER NOT NULL CHECK (start_ayah > 0),
        end_ayah INTEGER NOT NULL CHECK (end_ayah >= start_ayah),
        transcript TEXT NOT NULL DEFAULT '',
        rating TEXT NOT NULL CHECK (rating IN ('forgot', 'hard', 'good', 'easy')),
        started_at TEXT NOT NULL,
        completed_at TEXT NOT NULL
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS recitation_mistakes (
        mistake_id TEXT PRIMARY KEY,
        session_id TEXT NOT NULL,
        surah_number INTEGER NOT NULL,
        ayah_number INTEGER NOT NULL,
        expected_text TEXT NOT NULL,
        recognized_text TEXT NOT NULL DEFAULT '',
        mistake_kind TEXT NOT NULL CHECK (mistake_kind IN ('substituted', 'missing', 'extra')),
        confirmed_at TEXT NOT NULL,
        FOREIGN KEY (session_id) REFERENCES recitation_sessions(session_id) ON DELETE CASCADE
      )
    ''');
    await customStatement('''
      CREATE TABLE IF NOT EXISTS review_schedule (
        schedule_id TEXT PRIMARY KEY,
        surah_number INTEGER NOT NULL,
        ayah_number INTEGER NOT NULL,
        due_at TEXT NOT NULL,
        interval_days INTEGER NOT NULL DEFAULT 0 CHECK (interval_days >= 0),
        repetitions INTEGER NOT NULL DEFAULT 0 CHECK (repetitions >= 0),
        ease_factor REAL NOT NULL DEFAULT 2.5 CHECK (ease_factor >= 1.3),
        last_rating TEXT NOT NULL CHECK (last_rating IN ('forgot', 'hard', 'good', 'easy')),
        updated_at TEXT NOT NULL,
        UNIQUE (surah_number, ayah_number)
      )
    ''');
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_review_schedule_due ON review_schedule(due_at)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_recitation_mistakes_session ON recitation_mistakes(session_id)',
    );
  }

  Future<void> initializeDefaults() async {
    await transaction(() async {
      final existingSettings = await getLocalSettings();
      if (existingSettings == null) {
        await into(localSettings).insert(
          const LocalSettingsCompanion(
            id: Value(1),
            locale: Value('ar'),
            themeMode: Value('system'),
          ),
        );
      }
      final existingPosition = await getReadingPosition();
      if (existingPosition == null) {
        await into(readingPositions).insert(
          const ReadingPositionsCompanion(
            id: Value(1),
            surahNumber: Value(1),
            ayahNumber: Value(1),
            readingMode: Value('surah'),
          ),
        );
      }
      await into(appMetadata).insertOnConflictUpdate(
        AppMetadataCompanion.insert(key: 'schema_version', value: '5'),
      );
    });
  }

  Future<LocalSetting?> getLocalSettings() => (select(
    localSettings,
  )..where((row) => row.id.equals(1))).getSingleOrNull();

  Future<void> updateLocalSettings({String? locale, String? themeMode}) async {
    final current = await getLocalSettings();
    await into(localSettings).insertOnConflictUpdate(
      LocalSettingsCompanion(
        id: const Value(1),
        locale: Value(locale ?? current?.locale ?? 'ar'),
        themeMode: Value(themeMode ?? current?.themeMode ?? 'system'),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<ReadingPosition?> getReadingPosition() => (select(
    readingPositions,
  )..where((row) => row.id.equals(1))).getSingleOrNull();

  Future<void> saveReadingPosition({
    required int surahNumber,
    required int ayahNumber,
    String readingMode = 'surah',
  }) async {
    if (surahNumber < 1 || surahNumber > 114) {
      throw RangeError.range(surahNumber, 1, 114, 'surahNumber');
    }
    if (ayahNumber < 1) {
      throw RangeError.value(ayahNumber, 'ayahNumber', 'must be positive');
    }
    await into(readingPositions).insertOnConflictUpdate(
      ReadingPositionsCompanion(
        id: const Value(1),
        surahNumber: Value(surahNumber),
        ayahNumber: Value(ayahNumber),
        readingMode: Value(readingMode),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<String?> readMetadata(String key) async {
    final row = await (select(
      appMetadata,
    )..where((item) => item.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> saveMetadata({required String key, required String value}) =>
      into(appMetadata).insertOnConflictUpdate(
        AppMetadataCompanion.insert(
          key: key,
          value: value,
          updatedAt: Value(DateTime.now().toUtc()),
        ),
      );
}
