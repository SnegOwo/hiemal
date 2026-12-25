import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/screens/generalsearchscreen.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/widgets/listsortfilter.dart';
import 'package:hiemal_commons/hiemal_commons.dart';

BaseNode _anime(int id, {int? mine, double mean = 5}) => BaseNode(
      content: AnimeDetailed(
        id: id,
        title: 'Show $id',
        mean: mean,
        myListStatus: MyAnimeListStatus(status: 'completed', score: mine),
      ),
    );

void main() {
  setUp(() async {
    await S.load(const Locale('en'));
    user = User.fromJson({});
  });

  Future<List<int?>> filter(String value) async {
    final nodes = [
      _anime(1, mine: 10),
      _anime(2, mine: 8, mean: 9.5),
      _anime(3, mine: 0, mean: 9.9),
      _anime(4),
      // Some answers put it on the entry and leave an empty one inside.
      BaseNode(
        myListStatus: MyAnimeListStatus(status: 'watching', score: 9),
        content: AnimeDetailed(
            id: 5, title: 'Show 5', myListStatus: MyAnimeListStatus()),
      ),
    ];
    final option = myScoreFilter..value = value;
    final display = SortFilterDisplay(
      category: 'anime',
      sort: SortOption(name: 'Title', value: 'anime_title'),
      displayOption: const DisplayOption(
          displayType: DisplayType.list_vert,
          displaySubType: DisplaySubType.comfortable),
      filterOutputs: {option.apiFieldName!: option},
    );
    final result = await getSortedFilteredData(nodes, false, display, 'anime',
        isSorted: true);
    return result.map((e) => e.content?.id).toList();
  }

  test('filters by the score you gave, not the average', () async {
    expect(await filter('8+'), [1, 2, 5]);
    expect(await filter('10'), [1]);
    expect(await filter('Not scored'), [3, 4]);
  });

  test('is offered on lists but never sent to the API', () {
    expect(getFilterOptions('anime').first.fieldName, 'My score');
    expect(getFilterOptions('manga').first.fieldName, 'My score');
    expect(getAPIFieldsFromFilters('anime'), isNot(contains('my_score')));
  });
}
