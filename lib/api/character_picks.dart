import 'package:hiemal/api/anilist/anilist_client.dart';
import 'package:hiemal/screens/three_by_three_screen.dart';

/// Characters for a 3x3. They come from AniList, which has a picture and a
/// number of fans for everyone, and answers without an account.
class CharacterPicks {
  static const _fields = 'id name { userPreferred } image { large } favourites';

  /// The people of your best titles: first the favourite of each title, in the
  /// order you like the titles, then everyone else, the most loved first.
  static Future<List<GridPick>> of(List<GridPick> titles) async {
    // Titles that are only on AniList have no MyAnimeList id to ask for.
    final ids = [
      for (final title in titles)
        if (title.id > 0) title.id,
    ].take(50).toList();
    if (ids.isEmpty) return const [];
    final data = await AniListClient.query('''
      query (\$ids: [Int]) {
        Page(perPage: 50) {
          media(idMal_in: \$ids, type: ANIME) {
            idMal
            characters(sort: [ROLE, FAVOURITES_DESC], perPage: 6) {
              nodes { $_fields }
            }
          }
        }
      }''', {'ids': ids});
    final casts = <int, List<GridPick>>{};
    for (final media in _list(_map(data['Page'])['media'])) {
      final id = media['idMal'];
      if (id is int) {
        casts.putIfAbsent(id, () => _picks(_map(media['characters'])['nodes']));
      }
    }
    final first = <GridPick>[], rest = <GridPick>[], known = <int>{};
    for (final id in ids) {
      final cast = [...?casts[id]]..sort((a, b) => b.mean.compareTo(a.mean));
      final someone = cast.where((pick) => !known.contains(pick.id)).toList();
      for (final (i, pick) in someone.indexed) {
        known.add(pick.id);
        (i == 0 ? first : rest).add(pick);
      }
    }
    return [...first, ...rest..sort((a, b) => b.mean.compareTo(a.mean))];
  }

  static Future<List<GridPick>> search(String name) async {
    final data = await AniListClient.query('''
      query (\$name: String) {
        Page(perPage: 30) {
          characters(search: \$name, sort: [SEARCH_MATCH]) { $_fields }
        }
      }''', {'name': name});
    return _picks(_map(data['Page'])['characters']);
  }

  static Map<String, dynamic> _map(Object? value) =>
      value is Map<String, dynamic> ? value : const {};
  static Iterable<Map<String, dynamic>> _list(Object? value) =>
      value is List ? value.whereType<Map<String, dynamic>>() : const [];

  static List<GridPick> _picks(Object? nodes) => [
        for (final node in _list(nodes))
          if (node['id'] is int &&
              _map(node['name'])['userPreferred'] is String)
            GridPick(
              id: node['id'] as int,
              title: _map(node['name'])['userPreferred'] as String,
              poster: _map(node['image'])['large'] as String?,
              mean: (node['favourites'] as num?)?.toDouble() ?? 0,
            ),
      ];
}
