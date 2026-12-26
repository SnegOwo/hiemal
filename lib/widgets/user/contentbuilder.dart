import 'package:hiemal/widgets/common/app_refresh_indicator.dart';
import 'dart:convert';

import 'package:hiemal/api/auth/auth.dart';
import 'package:hiemal/api/maluser.dart';
import 'package:hiemal/cache/cachemanager.dart';
import 'package:hiemal/constant.dart';
import 'package:hiemal/enums.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/pages/animedetailed/reviewpage.dart';
import 'package:hiemal/screens/generalsearchscreen.dart';
import 'package:hiemal/screens/pick_for_me_screen.dart';
import 'package:hiemal/user/hompagepref.dart';
import 'package:hiemal/widgets/custombutton.dart';
import 'package:hiemal/widgets/customfuture.dart';
import 'package:hiemal/widgets/listsortfilter.dart';
import 'package:hiemal/widgets/loading/expandedwidget.dart';
import 'package:hiemal/widgets/user/contentlistwidget.dart';
import 'package:hiemal/widgets/user/customizedlist.dart';
import 'package:hiemal_commons/hiemal_commons.dart';
import 'package:flutter/material.dart';
import 'package:line_icons/line_icons.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/widgets/hiemal/shuttlecock.dart';
import 'package:hiemal/util/responsive_helper.dart';
import 'package:hiemal/util/android_widget_service.dart';
import 'package:hiemal/widgets/loading/skeleton.dart';

class CustomSearchInput {
  final int offset;
  final bool fromCache;
  final SortFilterDisplay sortFilterDisplay;
  final SortFilterDisplay? prevSortFilterDisplay;

  CustomSearchInput({
    required this.offset,
    required this.sortFilterDisplay,
    required this.fromCache,
    this.prevSortFilterDisplay,
  });
}

class UserContentBuilder extends StatefulWidget {
  static const String serviceName = 'UserContentBuilder';
  final String category;
  final String username;
  final String? refreshKey;
  final String? optionsCacheKey;
  final ValueChanged<int>? countChange;
  final EdgeInsets? listPadding;
  final ScrollController? controller;
  final SortOption? sortOption;
  final Future<List<BaseNode>> Function(CustomSearchInput) customFuture;
  final int pageSize;

  /// This is the plan-to-watch (or read) list: offer to pick one from it.
  final bool planned;

  const UserContentBuilder({
    this.planned = false,
    this.category = "anime",
    required this.username,
    Key? key,
    this.refreshKey,
    this.countChange,
    this.listPadding,
    this.controller,
    required this.customFuture,
    this.pageSize = 300,
    this.optionsCacheKey,
    this.sortOption,
  }) : super(key: key);

  @override
  _UserContentBuilderState createState() => _UserContentBuilderState();
}

class _UserContentBuilderState extends State<UserContentBuilder>
    with AutomaticKeepAliveClientMixin {
  late String key;
  List<BaseNode>? contentList;
  SearchStage research = SearchStage.notstarted;
  late String refKey;
  SortFilterDisplay? _sortFilterDisplay;
  SortFilterDisplay? _prevSortFilterDisplay;
  bool _enableSearch = false;
  TextEditingController _searchController = TextEditingController();
  final _searchNode = FocusNode();
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    refKey = MalAuth.codeChallenge(10);
    key = '${widget.category}-${widget.username}';
    _searchController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchNode.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_sortFilterDisplay == null) {
      _setSortFilterDisplayFuture();
    }
  }

  void _setSortFilterDisplayFuture() async {
    _sortFilterDisplay =
        await SortFilterDisplay.fromCache(_cacheKey, key, _defaultObject());
    _sortFilterDisplay =
        _sortFilterDisplay!.copyWith(category: widget.category);
    logHiemal(
        'SortFilterDisplay: $_cacheKey ${jsonEncode(_sortFilterDisplay)}');
    if (widget.sortOption != null) {
      _sortFilterDisplay = _sortFilterDisplay!.copyWith(
        sort: widget.sortOption!,
      );
    }
    if (mounted) setState(() {});
  }

  String get _cacheKey =>
      UserContentBuilder.serviceName + (widget.optionsCacheKey ?? '');

  SortFilterDisplay _defaultObject() {
    final isTablet = ResponsiveHelper.isTabletOrLarger(context);
    return SortFilterDisplay(
      sort: SortOption(name: 'Updated At', value: 'list_updated_at'),
      displayOption: DisplayOption(
        displayType: isTablet ? DisplayType.grid : user.pref.defaultDisplayType,
        displaySubType:
            isTablet ? DisplaySubType.compact : DisplaySubType.comfortable,
        gridCrossAxisCount: ResponsiveHelper.getCrossAxisCount(context),
      ),
      filterOutputs: {},
    );
  }

  Future<List<BaseNode>> getContentList({
    int offset = 0,
    bool fromCache = false,
  }) async {
    try {
      final sortFilterDisplay = _sortFilterDisplay!.copyWith(
        display: (_sortFilterDisplay?.displayOption.displaySubType ==
                    DisplaySubType.custom &&
                widget.category.notEquals('anime'))
            ? _sortFilterDisplay?.displayOption.copyWith(
                displayType: DisplayType.list_vert,
                displaySubType: DisplaySubType.comfortable,
              )
            : _sortFilterDisplay?.displayOption,
      );
      _sortFilterDisplay = sortFilterDisplay.clone();
      return _getFuture(fromCache, sortFilterDisplay, offset);
    } catch (e) {
      logHiemal(e);
      showToast(S.current.Couldnt_connect_network);
      return [];
    }
  }

  Future<List<BaseNode>> _getFuture(
    bool fromCache,
    SortFilterDisplay sortFilterDisplay,
    int offset,
  ) {
    return widget.customFuture(
      CustomSearchInput(
        offset: offset,
        sortFilterDisplay: sortFilterDisplay,
        fromCache: fromCache,
        prevSortFilterDisplay: _prevSortFilterDisplay,
      ),
    );
  }

  @override
  void didUpdateWidget(covariant UserContentBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (shouldRefresh(oldWidget)) {
      _refresh();
    }
  }

  Future<void> _refresh() async {
    if (_isRefreshing) return;
    logHiemal('Refreshing');
    _isRefreshing = true;
    refKey = MalAuth.codeChallenge(10);
    AndroidWidgets.syncSoon();
    if (mounted) setState(() {});

    await Future.delayed(const Duration(milliseconds: 500));
    _isRefreshing = false;
  }

  bool shouldRefresh(UserContentBuilder oldWidget) {
    return widget.category != oldWidget.category ||
        widget.refreshKey != oldWidget.refreshKey;
  }

  /// See-through only over a picture somebody chose to have behind it.
  Color get _ground => widget.username.equals('@me') && user.pref.bgPath != null
      ? Colors.transparent
      : HiemalPalette.of(context).frost;

  Widget _frostMessage(Widget child) => SizedBox.expand(
        child: ColoredBox(
          color: _ground,
          child: Center(child: child),
        ),
      );

  Widget _loadingSkeleton() => SizedBox.expand(
        child: ColoredBox(
          color: _ground,
          // No viewport here: this also sits in a SliverFillRemaining slot,
          // where a ListView breaks intrinsic-dimension queries.
          child: SkeletonShimmer(
            const Padding(
        padding: EdgeInsets.only(top: 25),
        child: Column(
          children: [
            // Flexible rows let the placeholder shrink in short panes
            // (e.g. the collapsed friend sheet) instead of overflowing.
            Flexible(child: SkeletonBox(height: 96)),
            SizedBox(height: 12),
            Flexible(child: SkeletonBox(height: 96)),
            SizedBox(height: 12),
            Flexible(child: SkeletonBox(height: 96)),
          ],
        ),
            ),
          ),
        ),
      );

  /// Search/sort row band over the top of the list.
  static const double _subHeaderHeight = 35;

  /// One standard row gap: below the band and between rows.
  static const double _rowGap = 12;

  @override
  Widget build(BuildContext context) {
    if (_sortFilterDisplay == null) return _loadingSkeleton();
    return AppRefreshIndicator(
      onRefresh: _refresh,
      // Frost surface: an empty/error/loading list must never fall through
      // to a default (grey/white) Material surface behind the viewport.
      child: ColoredBox(
        color: _ground,
        child: Stack(
          children: [
            Padding(
              padding: widget.listPadding ??
                  const EdgeInsets.only(top: _subHeaderHeight + _rowGap),
              child: InfinitePagination(
                scrollController: widget.controller,
                refKey: _sortFilterDisplay?.refKey(refKey),
                future: (offset) => getContentList(offset: offset),
                firstPageProgressIndicatorBuilder: (_) => _loadingSkeleton(),
                firstPageErrorIndicatorBuilder: (_) => _frostMessage(
                    showNoContent(text: S.current.Error_Loading_Content)),
                noItemsFoundIndicatorBuilder: (_) => _frostMessage(_empty()),
                pageSize: widget.pageSize,
                displayType: _sortFilterDisplay!.displayOption.displayType,
                countChange: widget.countChange,
                customFilterKey: '${_sortFilterDisplay!.filterOutputs.isEmpty}',
                enableCustomFilter:
                    _enableSearch && _searchController.text.isNotBlank,
                customFilterBuilder: (items) {
                  var list = items.expand((e) => e).toList();
                  if (_enableSearch && _searchController.text.isNotBlank) {
                    list = searchBaseNodes(list, _searchController.text);
                  }
                  return list;
                },
                gridChildCount:
                    _sortFilterDisplay!.displayOption.gridCrossAxisCount,
                itemBuilder: (_, item, index) {
                  return RepaintBoundary(
                    child: buildBaseNodePageItem(
                      widget.category,
                      item,
                      index,
                      _sortFilterDisplay!.displayOption.displayType,
                      showEdit: widget.username.equals("@me"),
                      displaySubType:
                          _sortFilterDisplay!.displayOption.displaySubType,
                      gridAxisCount:
                          _sortFilterDisplay!.displayOption.gridCrossAxisCount,
                      gridHeight: _sortFilterDisplay!.displayOption.gridHeight,
                      id: _sortFilterDisplay!.displayOption.id,
                    ),
                  );
                },
              ),
            ),
            SizedBox(
              width: MediaQuery.of(context).size.width,
              child: Material(
                color: _ground,
                child: _listSubHeaderWidget(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Your own empty lists come with something to play with.
  Widget _empty() => !widget.username.equals('@me') ||
          MediaQuery.sizeOf(context).height < 600 ||
          HiemalMotion.reduceMotion(context)
      ? showNoContent()
      : Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [const HiemalShuttlecock(), showNoContent()],
        );

  Widget _listSubHeaderWidget() {
    // No vertical padding: the band starts flush under the pinned bar, so the
    // list's own top padding (band + one row gap) sets the rhythm.
    return Container(
      key: const ValueKey('user-list-subheader'),
      width: double.infinity,
      height: _subHeaderHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15.0),
        child: SizedBox(
          height: 29.0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _searchButton(),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  widget.planned ? _pickButton() : _scoreButton(),
                  _posterModeButton(),
                  _sortDisplayRefresh(),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  ShadowButton _searchButton() {
    return ShadowButton(
      onPressed: _onStartSearch,
      padding: EdgeInsets.zero,
      shape: _enableSearch
          ? RoundedRectangleBorder(
              side: BorderSide(
                color: Theme.of(context).dividerColor,
                width: 1.0,
              ),
              borderRadius: BorderRadius.circular(32))
          : null,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          IconButton(
            onPressed: _onStartSearch,
            icon: Icon(
              Icons.search,
              size: 16.0,
            ),
          ),
          ExpandedSection(
            axis: Axis.horizontal,
            expand: _enableSearch,
            child: SizedBox(
              width: 80.0,
              height: 27.0,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 8.0, horizontal: 0.0),
                child: TextFormField(
                  controller: _searchController,
                  focusNode: _searchNode,
                  style: Theme.of(context).textTheme.bodySmall,
                  decoration: InputDecoration(
                    border: InputBorder.none,
                  ),
                ),
              ),
            ),
          ),
          ExpandedSection(
            axis: Axis.horizontal,
            expand: _enableSearch,
            child: IconButton(
              onPressed: () {
                _searchNode.unfocus();
                if (mounted)
                  setState(() {
                    _enableSearch = false;
                  });
              },
              icon: Icon(Icons.clear, size: 16.0),
            ),
          )
        ],
      ),
    );
  }

  void _onStartSearch() {
    if (!_enableSearch) {
      _searchNode.requestFocus();
      if (mounted)
        setState(() {
          _enableSearch = true;
        });
    }
  }

  Widget _sortDisplayRefresh() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        ShadowButton(
          onPressed: () {},
          padding: EdgeInsets.symmetric(horizontal: 5.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _refreshButton(),
              VerticalDivider(thickness: 1),
              _sortBySelect(),
            ],
          ),
        ),
      ],
    );
  }

  bool get _isPosterMode {
    final option = _sortFilterDisplay!.displayOption;
    return option.displayType == DisplayType.grid &&
        option.displaySubType == DisplaySubType.cover_only_grid &&
        option.gridCrossAxisCount == 2;
  }

  Widget _pickButton() => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => gotoPage(
            context: context,
            newPage: PickForMeScreen(category: widget.category)),
        child: const Tooltip(
          message: 'Pick one for me',
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 5, horizontal: 5),
            child: Icon(Icons.casino_outlined, size: 18),
          ),
        ),
      );

  /// The scores this list was given, one tap away.
  Widget _scoreButton() {
    final palette = HiemalPalette.of(context);
    final option = myScoreFilter;
    final chosen =
        _sortFilterDisplay!.filterOutputs[option.apiFieldName]?.value;
    return PopupMenuButton<String>(
      tooltip: 'By score',
      padding: EdgeInsets.zero,
      initialValue: chosen ?? '',
      onSelected: (value) {
        HiemalHaptics.select();
        final next = _sortFilterDisplay!.clone();
        value.isEmpty
            ? next.filterOutputs.remove(option.apiFieldName)
            : next.filterOutputs[option.apiFieldName!] = (option..value = value);
        _changeDropDownValue(next);
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: '', child: Text('Every score')),
        for (final value in option.values!)
          PopupMenuItem(value: value, child: Text(value)),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 5),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(chosen == null ? Icons.star_outline_rounded : Icons.star_rounded,
              size: 18, color: chosen == null ? null : palette.glacier),
          if (chosen != null) ...[
            const SizedBox(width: 2),
            Text(chosen == option.values!.last ? '-' : chosen,
                style: TextStyle(
                    fontFamily: 'Geist',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: palette.glacier)),
          ],
        ]),
      ),
    );
  }

  InkWell _posterModeButton() {
    final palette = HiemalPalette.of(context);
    final active = _isPosterMode;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: _togglePosterMode,
      child: Tooltip(
        message: active ? 'Standard list' : '2-column posters',
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 5),
          child: Icon(
            active ? Icons.view_list_rounded : Icons.grid_view_rounded,
            size: 18.0,
            color: active ? palette.glacier : null,
          ),
        ),
      ),
    );
  }

  void _togglePosterMode() {
    final current = _sortFilterDisplay!;
    final option = current.displayOption;
    final next = _isPosterMode
        ? option.copyWith(
            displayType: DisplayType.list_vert,
            displaySubType: DisplaySubType.comfortable,
            gridCrossAxisCount: 2,
          )
        : option.copyWith(
            displayType: DisplayType.grid,
            displaySubType: DisplaySubType.cover_only_grid,
            gridCrossAxisCount: 2,
            gridHeight: 280.0,
          );
    _changeDropDownValue(current.copyWith(display: next));
  }

  InkWell _refreshButton() {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: _refresh,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 5),
        child: Icon(Icons.refresh, size: 18.0),
      ),
    );
  }

  Widget _sortBySelect() {
    final filterOutputs = _sortFilterDisplay!.filterOutputs;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        showSortFilterDisplayModal(
          context: context,
          sortFilterDisplay: _sortFilterDisplay!.clone(),
          onSortFilterChange: _changeDropDownValue,
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 5),
        child: Icon(
            filterOutputs.isEmpty
                ? LineIcons.filter
                : filterLengthIcon(filterOutputs.length),
            size: 18.0),
      ),
    );
  }

  void _changeDropDownValue(SortFilterDisplay value) {
    _prevSortFilterDisplay = _sortFilterDisplay!.clone();
    _sortFilterDisplay = value.clone();
    value.toCache(_cacheKey, key);
    if (mounted) setState(() {});
  }

  @override
  bool get wantKeepAlive => true;
}
