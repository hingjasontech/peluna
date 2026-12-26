import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:peluna/config/constant.dart';
import 'package:peluna/models/date_format_option.dart';
import 'package:peluna/providers/app_providers.dart';
import 'package:peluna/providers/diary_providers.dart';
import 'package:peluna/providers/search_providers.dart';
import 'package:peluna/providers/settings_providers.dart';
import 'package:peluna/search/diary_search.dart';
import 'package:peluna/utils/utils.dart';
import 'package:peluna/views/widgets/score_circle_widget.dart';
import 'package:peluna/views/widgets/tag_pill.dart';

/// All-in-one diary search screen with keyword matching, quick tag filtering,
/// filter bottom sheet, and sorting.
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _clearKeyword() {
    _controller.clear();
    ref.read(diarySearchQueryProvider.notifier).setText('');
  }

  void _resetAll() {
    _controller.clear();
    ref.read(diarySearchQueryProvider.notifier).reset();
  }

  void _openDiary(DateTime date) {
    ref.read(selectedDateProvider.notifier).select(dateOnly(date));
    context.pushNamed('diary');
  }

  Future<void> _openFilterSheet() async {
    _focusNode.unfocus();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const _SearchFilterSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(diarySearchQueryProvider);
    final results = ref.watch(diarySearchResultsProvider);
    final allTags = ref.watch(allTagsProvider);
    final dateFormat = ref.watch(dateFormatProvider);
    final hasAnyDiaries = !ref.watch(diaryRepositoryProvider).isEmpty;

    final hasNonTagFilters =
        query.scope != DiarySearchScope.all ||
        query.hasScoreFilter ||
        query.weathers.isNotEmpty ||
        query.hasDateRange;

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: 0,
        title: TextField(
          controller: _controller,
          focusNode: _focusNode,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: ref.read(diarySearchQueryProvider.notifier).setText,
          decoration: InputDecoration(
            hintText: 'Search diaries, #tags...',
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            suffixIcon: query.text.isNotEmpty
                ? IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close),
                    onPressed: _clearKeyword,
                  )
                : null,
          ),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ControlsBar(
                query: query,
                resultCount: results.length,
                onOpenFilters: _openFilterSheet,
                onSortSelected: ref
                    .read(diarySearchQueryProvider.notifier)
                    .setSort,
              ),
              if (allTags.isNotEmpty)
                _QuickTagsBar(
                  allTags: allTags,
                  selectedTags: query.tags,
                  onToggleTag: ref
                      .read(diarySearchQueryProvider.notifier)
                      .toggleTag,
                ),
              if (hasNonTagFilters)
                _ActiveFilterStrip(query: query, dateFormat: dateFormat),
              Expanded(
                child: !hasAnyDiaries
                    ? _EmptySearchState(
                        icon: Icons.edit_note_outlined,
                        title: 'No diaries yet',
                        subtitle:
                            'Write your first diary entry and it will appear '
                            'here for searching and filtering.',
                        actionLabel: 'Write today',
                        onAction: () => _openDiary(ref.read(nowProvider)()),
                      )
                    : results.isEmpty
                    ? _EmptySearchState(
                        icon: Icons.search_off_outlined,
                        title: 'No matching diaries',
                        subtitle:
                            'Try a different keyword or adjust your active '
                            'filters.',
                        actionLabel: 'Clear search & filters',
                        onAction: _resetAll,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                        itemCount: results.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) => _SearchResultCard(
                          result: results[index],
                          dateFormat: dateFormat,
                          onTap: () => _openDiary(results[index].diary.date),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ControlsBar extends StatelessWidget {
  const _ControlsBar({
    required this.query,
    required this.resultCount,
    required this.onOpenFilters,
    required this.onSortSelected,
  });

  final DiarySearchQuery query;
  final int resultCount;
  final VoidCallback onOpenFilters;
  final ValueChanged<DiarySearchSort> onSortSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final countLabel = query.isEmpty
        ? '$resultCount ${resultCount == 1 ? 'diary' : 'diaries'}'
        : '$resultCount ${resultCount == 1 ? 'match' : 'matches'}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              countLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          ActionChip(
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            avatar: Icon(
              Icons.tune,
              size: 16,
              color: query.hasActiveFilters
                  ? colorScheme.onPrimaryContainer
                  : colorScheme.onSurfaceVariant,
            ),
            backgroundColor: query.hasActiveFilters
                ? colorScheme.primaryContainer
                : null,
            label: Text(
              query.activeFilterCount > 0
                  ? 'Filters (${query.activeFilterCount})'
                  : 'Filters',
              style: TextStyle(
                color: query.hasActiveFilters
                    ? colorScheme.onPrimaryContainer
                    : null,
              ),
            ),
            onPressed: onOpenFilters,
          ),
          const SizedBox(width: 6),
          PopupMenuButton<DiarySearchSort>(
            tooltip: 'Sort results',
            position: PopupMenuPosition.under,
            offset: const Offset(0, 6),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            onSelected: onSortSelected,
            itemBuilder: (context) => [
              for (final sort in DiarySearchSort.values)
                PopupMenuItem<DiarySearchSort>(
                  value: sort,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          sort.label,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: query.sort == sort
                                ? colorScheme.primary
                                : null,
                            fontWeight: query.sort == sort
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                      if (query.sort == sort) ...[
                        const SizedBox(width: 12),
                        Icon(Icons.check, size: 18, color: colorScheme.primary),
                      ],
                    ],
                  ),
                ),
            ],
            child: IgnorePointer(
              child: ActionChip(
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                avatar: Icon(
                  Icons.swap_vert,
                  size: 16,
                  color: colorScheme.onSurfaceVariant,
                ),
                label: Text(_shortSortLabel(query.sort)),
                onPressed: () {},
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _shortSortLabel(DiarySearchSort sort) => switch (sort) {
    DiarySearchSort.newest => 'Newest',
    DiarySearchSort.oldest => 'Oldest',
    DiarySearchSort.highestScore => 'High score',
    DiarySearchSort.lowestScore => 'Low score',
    DiarySearchSort.relevance => 'Relevant',
  };
}

/// Horizontal row of clickable `#tag` chips directly on the Search screen so
/// filtering by tags is always one tap away.
class _QuickTagsBar extends StatelessWidget {
  const _QuickTagsBar({
    required this.allTags,
    required this.selectedTags,
    required this.onToggleTag,
  });

  final List<String> allTags;
  final Set<String> selectedTags;
  final ValueChanged<String> onToggleTag;

  bool _isSelected(String tag) {
    final lower = tag.toLowerCase();
    return selectedTags.any((item) => item.toLowerCase() == lower);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Row(
        spacing: 8,
        children: [
          for (final tag in allTags)
            FilterChip(
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              label: Text('#$tag'),
              selected: _isSelected(tag),
              onSelected: (_) => onToggleTag(tag),
            ),
        ],
      ),
    );
  }
}

class _ActiveFilterStrip extends ConsumerWidget {
  const _ActiveFilterStrip({required this.query, required this.dateFormat});

  final DiarySearchQuery query;
  final DateFormatOption dateFormat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(diarySearchQueryProvider.notifier);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Row(
        spacing: 8,
        children: [
          if (query.scope != DiarySearchScope.all)
            InputChip(
              visualDensity: VisualDensity.compact,
              label: Text('In: ${query.scope.label}'),
              onDeleted: () => notifier.setScope(DiarySearchScope.all),
            ),
          for (final score in Score.values)
            if (query.scores.contains(score))
              InputChip(
                visualDensity: VisualDensity.compact,
                avatar: ScoreCircleWidget(
                  index: Score.getIndex(score),
                  size: 18,
                ),
                label: Text(Score.labels[Score.getIndex(score)]),
                onDeleted: () => notifier.toggleScore(score),
              ),
          if (query.includeUnscored)
            InputChip(
              visualDensity: VisualDensity.compact,
              label: const Text('Unscored'),
              onDeleted: notifier.toggleUnscored,
            ),
          for (final weather in Weather.labels)
            if (query.weathers.contains(weather))
              InputChip(
                visualDensity: VisualDensity.compact,
                avatar: Icon(Weather.iconFor(weather), size: 16),
                label: Text(weather),
                onDeleted: () => notifier.toggleWeather(weather),
              ),
          if (query.hasDateRange)
            InputChip(
              visualDensity: VisualDensity.compact,
              avatar: const Icon(Icons.date_range, size: 16),
              label: Text(
                dateFormat.formatRange(query.startDate, query.endDate),
              ),
              onDeleted: notifier.clearDateRange,
            ),
          TextButton(
            onPressed: notifier.clearFilters,
            child: const Text('Clear filters'),
          ),
        ],
      ),
    );
  }
}

class _SearchFilterSheet extends ConsumerWidget {
  const _SearchFilterSheet();

  Future<void> _pickDateRange(BuildContext context, WidgetRef ref) async {
    final today = dateOnly(ref.read(nowProvider)());
    final query = ref.read(diarySearchQueryProvider);
    final initialStart = query.startDate ?? addDays(today, -29);
    final initialEnd = query.endDate ?? today;

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(today.year - 50, 1, 1),
      lastDate: DateTime(today.year + 50, 12, 31),
      initialDateRange: DateTimeRange(
        start: initialStart.isAfter(initialEnd) ? initialEnd : initialStart,
        end: initialEnd,
      ),
      helpText: 'Filter by date range',
      saveText: 'Apply',
    );

    if (picked == null) return;
    ref
        .read(diarySearchQueryProvider.notifier)
        .setDateRange(picked.start, picked.end);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(diarySearchQueryProvider);
    final results = ref.watch(diarySearchResultsProvider);
    final allTags = ref.watch(allTagsProvider);
    final dateFormat = ref.watch(dateFormatProvider);
    final notifier = ref.read(diarySearchQueryProvider.notifier);
    final today = dateOnly(ref.watch(nowProvider)());
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
              child: Row(
                children: [
                  Text(
                    'Filters',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  if (query.hasActiveFilters)
                    TextButton(
                      onPressed: notifier.clearFilters,
                      child: const Text('Reset'),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  const _FilterSectionTitle('Search in'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final scope in DiarySearchScope.values)
                        ChoiceChip(
                          label: Text(scope.label),
                          selected: query.scope == scope,
                          onSelected: (_) => notifier.setScope(scope),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const _FilterSectionTitle('Score'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var index = 0; index < Score.values.length; index++)
                        FilterChip(
                          avatar: ScoreCircleWidget(index: index, size: 20),
                          label: Text(Score.labels[index]),
                          selected: query.scores.contains(Score.values[index]),
                          onSelected: (_) =>
                              notifier.toggleScore(Score.values[index]),
                        ),
                      FilterChip(
                        label: const Text('Unscored'),
                        selected: query.includeUnscored,
                        onSelected: (_) => notifier.toggleUnscored(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const _FilterSectionTitle('Weather'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (
                        var index = 0;
                        index < Weather.labels.length;
                        index++
                      )
                        FilterChip(
                          avatar: Icon(Weather.icons[index], size: 18),
                          label: Text(Weather.labels[index]),
                          selected: query.weathers.contains(
                            Weather.labels[index],
                          ),
                          onSelected: (_) =>
                              notifier.toggleWeather(Weather.labels[index]),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const _FilterSectionTitle('Date range'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionChip(
                        label: const Text('Last 7D'),
                        onPressed: () =>
                            notifier.setDateRange(addDays(today, -6), today),
                      ),
                      ActionChip(
                        label: const Text('Last 30D'),
                        onPressed: () =>
                            notifier.setDateRange(addDays(today, -29), today),
                      ),
                      ActionChip(
                        label: const Text('This month'),
                        onPressed: () => notifier.setDateRange(
                          DateTime(today.year, today.month, 1),
                          today,
                        ),
                      ),
                      ActionChip(
                        label: const Text('This year'),
                        onPressed: () => notifier.setDateRange(
                          DateTime(today.year, 1, 1),
                          today,
                        ),
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.date_range, size: 16),
                        label: Text(
                          query.hasDateRange
                              ? dateFormat.formatRange(
                                  query.startDate,
                                  query.endDate,
                                )
                              : 'Custom range',
                        ),
                        onPressed: () => _pickDateRange(context, ref),
                      ),
                      if (query.hasDateRange)
                        ActionChip(
                          avatar: const Icon(Icons.close, size: 16),
                          label: const Text('Clear dates'),
                          onPressed: notifier.clearDateRange,
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const _FilterSectionTitle('Tags'),
                  const SizedBox(height: 8),
                  if (allTags.isEmpty)
                    Text(
                      'No tags saved in any diary yet.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final tag in allTags)
                          FilterChip(
                            label: Text('#$tag'),
                            selected: query.tags.any(
                              (t) => t.toLowerCase() == tag.toLowerCase(),
                            ),
                            onSelected: (_) => notifier.toggleTag(tag),
                          ),
                      ],
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'Show ${results.length} '
                    '${results.length == 1 ? 'result' : 'results'}',
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _FilterSectionTitle extends StatelessWidget {
  const _FilterSectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.titleSmall?.copyWith(
        color: theme.colorScheme.primary,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _SearchResultCard extends StatelessWidget {
  const _SearchResultCard({
    required this.result,
    required this.dateFormat,
    required this.onTap,
  });

  final DiarySearchResult result;
  final DateFormatOption dateFormat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final diary = result.diary;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final scoreIndex = diary.score == null ? -1 : Score.getIndex(diary.score!);
    final weatherIcon = Weather.iconFor(diary.weather);
    final content = (diary.content ?? '').trim();
    final tags = (diary.tags ?? const <String>[])
        .map((tag) => tag.trim())
        .where((tag) => tag.isNotEmpty)
        .toList(growable: false);

    return Card.filled(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Text(
                          dateFormat.format(diary.date),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            weekdayShortName(diary.date),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (weatherIcon != null) ...[
                    Icon(
                      weatherIcon,
                      size: 20,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (scoreIndex != -1)
                    ScoreCircleWidget(index: scoreIndex, size: 26),
                ],
              ),
              if (content.isNotEmpty) ...[
                const SizedBox(height: 10),
                _HighlightedSnippet(text: content, terms: result.matchedTerms),
              ] else ...[
                const SizedBox(height: 8),
                Text(
                  'No text entry',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
              if (tags.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [for (final tag in tags) TagPill(tag: tag)],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _HighlightedSnippet extends StatelessWidget {
  const _HighlightedSnippet({required this.text, required this.terms});

  final String text;
  final List<String> terms;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final baseStyle = theme.textTheme.bodyMedium?.copyWith(
      color: colorScheme.onSurface,
      height: 1.4,
    );

    final normalized = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (terms.isEmpty) {
      return Text(
        normalized,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: baseStyle,
      );
    }

    final snippet = _excerptAroundMatch(normalized, terms);
    final spans = _buildHighlightedSpans(
      snippet,
      terms,
      highlightStyle: baseStyle?.copyWith(
        backgroundColor: colorScheme.primaryContainer,
        color: colorScheme.onPrimaryContainer,
        fontWeight: FontWeight.w700,
      ),
    );

    return Text.rich(
      TextSpan(style: baseStyle, children: spans),
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
    );
  }

  static String _excerptAroundMatch(String text, List<String> terms) {
    if (text.length <= 180) return text;

    final lower = text.toLowerCase();
    var firstIndex = -1;
    for (final term in terms) {
      final index = lower.indexOf(term);
      if (index != -1 && (firstIndex == -1 || index < firstIndex)) {
        firstIndex = index;
      }
    }

    if (firstIndex <= 40) return text;
    final start = math.max(0, firstIndex - 36);
    return '…${text.substring(start).trimLeft()}';
  }

  static List<TextSpan> _buildHighlightedSpans(
    String text,
    List<String> terms, {
    TextStyle? highlightStyle,
  }) {
    final pattern = terms
        .where((term) => term.isNotEmpty)
        .map(RegExp.escape)
        .join('|');
    if (pattern.isEmpty) return [TextSpan(text: text)];

    final regex = RegExp(pattern, caseSensitive: false);
    final spans = <TextSpan>[];
    var cursor = 0;

    for (final match in regex.allMatches(text)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, match.start)));
      }
      spans.add(
        TextSpan(
          text: text.substring(match.start, match.end),
          style: highlightStyle,
        ),
      );
      cursor = match.end;
    }

    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }
    return spans;
  }
}

class _EmptySearchState extends StatelessWidget {
  const _EmptySearchState({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Card.filled(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 42, color: colorScheme.primary),
                const SizedBox(height: 12),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton.tonal(
                  onPressed: onAction,
                  child: Text(actionLabel),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
