import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/update/update_check.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('isNewerVersion', () {
    test('newer version wins on any segment', () {
      expect(isNewerVersion('0.1.3', '0.1.2'), isTrue);
      expect(isNewerVersion('0.2.0', '0.1.9'), isTrue);
      expect(isNewerVersion('1.0.0', '0.9.9'), isTrue);
    });

    test('same version is not newer', () {
      expect(isNewerVersion('0.1.2', '0.1.2'), isFalse);
    });

    test('older version is not newer', () {
      expect(isNewerVersion('0.1.1', '0.1.2'), isFalse);
      expect(isNewerVersion('0.0.9', '0.1.0'), isFalse);
    });

    test('missing segments count as zero', () {
      expect(isNewerVersion('0.2', '0.1.9'), isTrue);
      expect(isNewerVersion('0.1.2', '0.1.2.0'), isFalse);
      expect(isNewerVersion('0.1.2.1', '0.1.2'), isTrue);
    });

    test('suffix is ignored', () {
      expect(isNewerVersion('0.1.3-alpha', '0.1.2-alpha'), isTrue);
      expect(isNewerVersion('0.1.2-beta', '0.1.2-alpha'), isFalse);
    });
  });

  group('AppUpdate.fromJson', () {
    test('valid manifest', () {
      final update = AppUpdate.fromJson({
        'version': '0.1.3-alpha',
        'url': 'https://example.com/hiemal.apk',
        'notes': 'Fixed the thing',
      });
      expect(update, isNotNull);
      expect(update!.version, '0.1.3-alpha');
      expect(update.url, 'https://example.com/hiemal.apk');
      expect(update.notes, 'Fixed the thing');
    });

    test('notes default to empty', () {
      final update = AppUpdate.fromJson({
        'version': '0.1.3',
        'url': 'https://example.com',
      });
      expect(update?.notes, '');
    });

    test('missing version is rejected', () {
      expect(AppUpdate.fromJson({'url': 'https://example.com'}), isNull);
    });

    test('missing url is rejected', () {
      expect(AppUpdate.fromJson({'version': '0.1.3'}), isNull);
    });

    test('empty strings are rejected', () {
      expect(
        AppUpdate.fromJson({'version': '', 'url': 'https://example.com'}),
        isNull,
      );
      expect(AppUpdate.fromJson({'version': '0.1.3', 'url': ''}), isNull);
    });

    test('non-string fields are rejected', () {
      expect(AppUpdate.fromJson({'version': 1, 'url': 'https://example.com'}),
          isNull);
      expect(AppUpdate.fromJson({'version': '0.1.3', 'url': null}), isNull);
    });
  });

  test('fetchAppUpdate reads the manifest from the configured URL', () async {
    final requests = <Uri>[];
    final client = MockClient((request) async {
      requests.add(request.url);
      return http.Response(
        jsonEncode({
          'version': '0.1.3-alpha',
          'url': 'https://example.com/hiemal.apk',
          'notes': 'Monthly stats\nBetter transitions',
        }),
        200,
      );
    });
    final update = await fetchAppUpdate(client: client);
    expect(requests.single.toString(), updateManifestUrl);
    expect(update?.version, '0.1.3-alpha');
    expect(update?.url, 'https://example.com/hiemal.apk');
    expect(update?.notes, contains('Monthly stats'));
  });

  test('fetchAppUpdate falls back to the GitHub release feed', () async {
    final requests = <Uri>[];
    final client = MockClient((request) async {
      requests.add(request.url);
      if (request.url.toString() == updateManifestUrl) {
        return http.Response('not found', 404);
      }
      return http.Response(
        jsonEncode({
          'tag_name': 'v0.1.3-alpha',
          'body': 'what changed',
          'assets': [
            {'name': 'hiemal-0.1.3-alpha-release.apk', 'browser_download_url': 'https://example.com/new.apk'},
          ],
        }),
        200,
      );
    });
    final update = await fetchAppUpdate(client: client);
    expect(requests.map((u) => u.toString()),
        [updateManifestUrl, updateReleaseApiUrl]);
    expect(update?.version, '0.1.3-alpha');
    expect(update?.url, 'https://example.com/new.apk');
    expect(update?.notes, 'what changed');
  });
}
