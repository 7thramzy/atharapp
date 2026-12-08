import 'package:athaar/features/notifications/data/bundled_announcements_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('loads reviewed announcements from a versioned local asset', () async {
    var requestedPath = '';
    final repository = BundledAnnouncementsRepository(
      loadAsset: (path) async {
        requestedPath = path;
        return '''
        {
          "schemaVersion": 1,
          "announcements": [
            {
              "id": "release-note-1",
              "title": "تحديث أثَر",
              "body": "تحسينات محلية",
              "publishedAt": "2026-12-04"
            }
          ]
        }
        ''';
      },
    );

    final items = await repository.load();

    expect(requestedPath, BundledAnnouncementsRepository.assetPath);
    expect(items, hasLength(1));
    expect(items.single.id, 'release-note-1');
    expect(items.single.title, 'تحديث أثَر');
  });

  test('rejects unsupported content schema', () async {
    final repository = BundledAnnouncementsRepository(
      loadAsset: (_) async => '{"schemaVersion": 2, "announcements": []}',
    );

    expect(repository.load(), throwsFormatException);
  });

  test('rejects duplicate announcement IDs', () async {
    final repository = BundledAnnouncementsRepository(
      loadAsset: (_) async => '''
        {
          "schemaVersion": 1,
          "announcements": [
            {"id":"same","title":"A","body":"B","publishedAt":"2026-12-04"},
            {"id":"same","title":"C","body":"D","publishedAt":"2026-12-04"}
          ]
        }
      ''',
    );

    expect(repository.load(), throwsFormatException);
  });
}
