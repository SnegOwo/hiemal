import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:hiemal/api/hiemalapi.dart';
import 'package:hiemal/api/malapi.dart';
import 'package:hiemal/api/maluser.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/util/local_profile_service.dart';
import 'package:hiemal/util/upcoming_releases.dart';
import 'package:hiemal_commons/commons.dart';

/// Pushes a small local snapshot to the Android home-screen widgets.
///
/// The native widgets never talk to MAL or hold a token: they only render the
/// last successful snapshot written by this service. Everything here is
/// best-effort; a failed sync leaves the last widget data in place.
class AndroidWidgets {
  AndroidWidgets._();

  static const MethodChannel _channel =
      MethodChannel('com.sneg.hiemal/native');

  /// Matches HiemalWidgetArt.MAX_ITEMS.
  static const _shownTitles = 6;
  static bool _syncing = false;
  static Timer? _debounce;

  static void syncSoon({Duration delay = const Duration(seconds: 3)}) {
    if (!Platform.isAndroid) return;
    _debounce?.cancel();
    _debounce = Timer(delay, () {
      sync();
    });
  }

  static Future<void> sync() async {
    if (!Platform.isAndroid || _syncing) return;
    _syncing = true;
    try {
      await LocalProfileService.i.load();
      final localOnly = LocalProfileService.i.useLocal;
      if (!localOnly && user.status != AuthStatus.AUTHENTICATED) {
        await _push(user: null, items: [], upcoming: []);
        return;
      }

      final username = await _username(localOnly);
      final nodes = <Node>[];
      final posterUrls = <int, String>{};
      final items = <Map<String, dynamic>>[];
      Map<String, String> previousPosterUrls = {};
      try {
        final raw = await _channel.invokeMethod<String>('getWidgetData');
        if (raw != null && raw.isNotEmpty) {
          final old = jsonDecode(raw);
          if (old is Map) {
            for (final key in const ['items', 'upcoming']) {
              final list = old[key];
              if (list is List) {
                for (final entry in list) {
                  if (entry is Map) {
                    final id = '${entry['posterId'] ?? ''}';
                    final url = '${entry['posterUrl'] ?? ''}';
                    if (id.isNotEmpty) previousPosterUrls[id] = url;
                  }
                }
              }
            }
          }
        }
      } catch (e) {
        logHiemal('widget previous snapshot unavailable: $e');
      }

      if (localOnly) {
        final localEntries = LocalProfileService.i
            .entriesByStatus('watching')
            .where((e) => e['category'] != 'manga')
            .toList();
        for (var index = 0; index < localEntries.length; index++) {
          final entry = localEntries[index];
          final id = int.tryParse('${entry['id']}');
          if (id == null) continue;
          final title = '${entry['title'] ?? 'Untitled'}';
          int? totalEpisodes;
          String? airingStatus;
          String? picture = entry['picture'] as String?;
          if (index < _shownTitles) {
            try {
              final detailed = await MalApi.getAnimeDetails(
                id,
                fields: ['num_episodes', 'status', 'main_picture', 'title'],
                fromCache: true,
              ).timeout(const Duration(seconds: 6));
              totalEpisodes = detailed.numEpisodes;
              airingStatus = detailed.status;
              if (picture == null || picture.isEmpty) {
                picture = detailed.mainPicture?.large ??
                    detailed.mainPicture?.medium;
              }
            } catch (e) {
              logHiemal('widget local detail unavailable for $id: $e');
            }
          }
          final node = Node(
            id: id,
            title: title,
            nodeCategory: 'anime',
            status: airingStatus,
            mainPicture: picture != null
                ? Picture(large: picture)
                : null,
            numEpisodes: totalEpisodes,
          );
          nodes.add(node);
          if (picture is String && picture.isNotEmpty) posterUrls[id] = picture;
          items.add({
            'id': id,
            'title': title,
            'episodesWatched': (entry['episodes'] as num?)?.toInt() ?? 0,
            'totalEpisodes': totalEpisodes,
            'score': (entry['score'] as num?)?.toInt(),
            'posterId': '$id',
            'posterUrl': posterUrls[id] ?? '',
          });
        }
      } else {
        try {
          final result = await MalUser.getMyContentList(
            category: 'anime',
            status: 'watching',
            limit: 20,
            fromCache: true,
          );
          for (final base in result.data ?? []) {
            final node = base.content;
            final id = node?.id;
            if (node == null || id == null) continue;
            final mls = base.myListStatus ?? node.myListStatus;
            final animeStatus =
                mls is MyAnimeListStatus ? mls : null;
            final picture =
                node.mainPicture?.large ?? node.mainPicture?.medium;
            if (picture != null && picture.isNotEmpty) posterUrls[id] = picture;
            nodes.add(node);
            items.add({
              'id': id,
              'title': node.title ?? 'Untitled',
              'episodesWatched': animeStatus?.numEpisodesWatched ?? 0,
              'totalEpisodes': node.numEpisodes,
              'score': animeStatus?.score,
              'posterId': '$id',
              'posterUrl': picture ?? '',
            });
          }
        } catch (e) {
          logHiemal('widget watchlist unavailable: $e');
        }
      }

      final upcoming = <Map<String, dynamic>>[];
      if (nodes.isNotEmpty) {
        var schedule = <int, ScheduleData>{};
        try {
          schedule = await HiemalApi.i.scheduleForMalIds;
        } catch (e) {
          logHiemal('widget schedule unavailable: $e');
        }
        try {
          final releases = await buildUpcomingReleases(
            nodes: nodes,
            scheduleById: schedule,
            now: DateTime.now(),
          );
          for (final release in releases.take(2)) {
            final node = release.node;
            final id = node.id;
            if (id == null) continue;
            upcoming.add({
              'id': id,
              'title': node.title ?? 'Untitled',
              'episode': release.episode,
              'airTime': release.airTime.millisecondsSinceEpoch,
              'posterId': '$id',
              'posterUrl': posterUrls[id] ?? '',
            });
          }
        } catch (e) {
          logHiemal('widget upcoming unavailable: $e');
        }
      }

      // Only what the widest widget can show, plus the next episode.
      final shownItems = items.take(_shownTitles).toList();
      final shownUpcoming = upcoming.take(1).toList();
      final posters = <String, Uint8List>{};
      final posterIds = <String>{
        for (final item in shownItems) '${item['posterId']}',
        for (final item in shownUpcoming) '${item['posterId']}',
      };
      await Future.wait(posterIds.map((id) async {
        final url = posterUrls[int.tryParse(id)];
        if (url == null || url.isEmpty) return;
        try {
          final has = await _channel.invokeMethod<bool>(
            'hasWidgetPoster',
            {'id': id},
          );
          if (has == true && previousPosterUrls[id] == url) return;
          final response = await Dio().get<List<int>>(
            url,
            options: Options(
              responseType: ResponseType.bytes,
              receiveTimeout: const Duration(seconds: 8),
              sendTimeout: const Duration(seconds: 8),
            ),
          );
          final data = response.data;
          if (response.statusCode == 200 && data != null && data.isNotEmpty) {
            posters[id] = Uint8List.fromList(data);
          }
        } catch (e) {
          logHiemal('widget poster unavailable for $id: $e');
        }
      }));

      await _push(
        user: username,
        items: shownItems,
        upcoming: shownUpcoming,
        posters: posters,
      );
    } catch (e) {
      logHiemal('widget sync failed: $e');
    } finally {
      _syncing = false;
    }
  }

  static Future<String?> _username(bool localOnly) async {
    if (localOnly) {
      return LocalProfileService.i.profile?['name'] as String?;
    }
    try {
      final prof = await MalUser.getUserInfo(fromCache: true);
      return prof.name;
    } catch (e) {
      logHiemal('widget profile unavailable: $e');
      return null;
    }
  }

  static Future<void> _push({
    required String? user,
    required List<Map<String, dynamic>> items,
    required List<Map<String, dynamic>> upcoming,
    Map<String, Uint8List> posters = const {},
  }) async {
    final snapshot = jsonEncode({
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
      'user': user,
      'items': items,
      'upcoming': upcoming,
    });
    try {
      await _channel.invokeMethod<bool>('updateWidgetData', {
        'snapshot': snapshot,
        'posters': posters,
      });
    } catch (e) {
      logHiemal('widget push failed: $e');
    }
  }
}
