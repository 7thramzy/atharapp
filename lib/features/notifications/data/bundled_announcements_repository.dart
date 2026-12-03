import 'dart:convert';

import 'package:flutter/services.dart';

class AdminAnnouncement {
  const AdminAnnouncement({
    required this.id,
    required this.title,
    required this.body,
    required this.publishedAt,
  });

  final String id;
  final String title;
  final String body;
  final String publishedAt;

  factory AdminAnnouncement.fromJson(Map<String, dynamic> json) {
    String requiredString(String key) {
      final value = json[key];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('Announcement field "$key" is required.');
      }
      return value.trim();
    }

    return AdminAnnouncement(
      id: requiredString('id'),
      title: requiredString('title'),
      body: requiredString('body'),
      publishedAt: requiredString('publishedAt'),
    );
  }
}

/// Reads reviewed announcements shipped with the app; it never performs
/// network requests or identifies a device.
class BundledAnnouncementsRepository {
  BundledAnnouncementsRepository({
    Future<String> Function(String path)? loadAsset,
  }) : _loadAsset = loadAsset ?? rootBundle.loadString;

  static const assetPath =
      'assets/content/announcements/announcements-v1.json';

  final Future<String> Function(String path) _loadAsset;

  Future<List<AdminAnnouncement>> load() async {
    final decoded = jsonDecode(await _loadAsset(assetPath));
    if (decoded is! Map<String, dynamic> || decoded['schemaVersion'] != 1) {
      throw const FormatException('Unsupported announcements schema.');
    }
    final entries = decoded['announcements'];
    if (entries is! List) {
      throw const FormatException('Announcements must be a list.');
    }
    final announcements = entries
        .map((entry) {
          if (entry is! Map) {
            throw const FormatException('Invalid announcement entry.');
          }
          return AdminAnnouncement.fromJson(
            Map<String, dynamic>.from(entry),
          );
        })
        .toList(growable: false);
    final ids = announcements.map((item) => item.id).toSet();
    if (ids.length != announcements.length) {
      throw const FormatException('Announcement IDs must be unique.');
    }
    return announcements;
  }
}
