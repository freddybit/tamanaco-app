import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Immutable option inside a drill-down filter category.
/// A `null` [value] represents the default "all / unfiltered" choice.
final class DrillDownFilterOption {
  const DrillDownFilterOption({
    required this.value,
    required this.label,
    this.count,
    this.accentColor,
  });

  final String? value;
  final String label;
  final int? count;
  final Color? accentColor;
}

/// Immutable filter category shown at the root level of the drill-down modal.
final class DrillDownFilterCategory {
  const DrillDownFilterCategory({
    required this.id,
    required this.title,
    required this.defaultLabel,
    required this.options,
    this.selectedValue,
    this.searchable = false,
    this.searchHint = 'Buscar...',
    this.searchThreshold = 6,
  });

  final String id;
  final String title;
  final String defaultLabel;
  final List<DrillDownFilterOption> options;
  final String? selectedValue;
  final bool searchable;
  final String searchHint;
  final int searchThreshold;

  String labelForValue(String? value) {
    if (value == null) return defaultLabel;
    for (final option in options) {
      if (option.value == value) return option.label;
    }
    return defaultLabel;
  }
}

/// Compact filter trigger button (minimum height 44px) designed to fit cleanly
/// on narrow 360px viewports with optional active filter count badge.
class FilterTriggerButton extends StatelessWidget {
  const FilterTriggerButton({
    super.key,
    required this.activeCount,
    required this.summaryLabel,
    required this.onTap,
  });

  final int activeCount;
  final String summaryLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = AppTheme.isDark(context);
    final isActive = activeCount > 0;

    final bgColor = isActive
        ? (isDark ? AppTheme.darkPrimarySoft : AppTheme.brandPrimarySoft)
        : AppTheme.cardColor(context);
    final borderColor = isActive
        ? (isDark ? AppTheme.darkPrimaryBorder : AppTheme.brandPrimaryBorder)
        : AppTheme.borderColor(context);
    final foreground =
        isActive ? scheme.primary : AppTheme.textPrimary(context);
    final summaryColor =
        isActive ? scheme.primary : AppTheme.textMuted(context);

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: AppTheme.minTapTarget),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: <Widget>[
              Icon(Icons.tune_rounded, size: 18, color: foreground),
              const SizedBox(width: 8),
              Text(
                'Filtrar',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: foreground,
                ),
              ),
              if (isActive) ...<Widget>[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$activeCount',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: scheme.onPrimary,
                    ).tabular,
                  ),
                ),
              ],
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  summaryLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                    color: summaryColor,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: summaryColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens a modal bottom sheet with in-sheet drill-down navigation between
/// filter categories and their vertical option lists.
///
/// Returns a map `{categoryId: selectedValue}` when the user taps **Aplicar**,
/// or `null` when dismissed without applying.
Future<Map<String, String?>?> showDrillDownFilterSheet({
  required BuildContext context,
  required List<DrillDownFilterCategory> categories,
  String title = 'Filtros',
}) {
  return showModalBottomSheet<Map<String, String?>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.cardColor(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) => _DrillDownFilterSheet(
      title: title,
      categories: categories,
    ),
  );
}

class _DrillDownFilterSheet extends StatefulWidget {
  const _DrillDownFilterSheet({
    required this.title,
    required this.categories,
  });

  final String title;
  final List<DrillDownFilterCategory> categories;

  @override
  State<_DrillDownFilterSheet> createState() => _DrillDownFilterSheetState();
}

class _DrillDownFilterSheetState extends State<_DrillDownFilterSheet> {
  late final Map<String, String?> _draft;
  final TextEditingController _searchController = TextEditingController();
  String? _activeCategoryId;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _draft = <String, String?>{
      for (final category in widget.categories)
        category.id: category.selectedValue,
    };
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  DrillDownFilterCategory? get _activeCategory {
    final id = _activeCategoryId;
    if (id == null) return null;
    for (final category in widget.categories) {
      if (category.id == id) return category;
    }
    return null;
  }

  bool get _hasAnySelection => _draft.values.any((value) => value != null);

  void _openCategory(String categoryId) {
    HapticFeedback.selectionClick();
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _activeCategoryId = categoryId;
    });
  }

  void _goBack() {
    HapticFeedback.selectionClick();
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _activeCategoryId = null;
    });
  }

  void _clearAll() {
    HapticFeedback.selectionClick();
    setState(() {
      for (final key in _draft.keys.toList(growable: false)) {
        _draft[key] = null;
      }
    });
  }

  void _apply() {
    HapticFeedback.selectionClick();
    Navigator.of(context).pop(Map<String, String?>.from(_draft));
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.viewInsetsOf(context).bottom;
    final maxSheetHeight = MediaQuery.sizeOf(context).height * 0.78;
    final activeCategory = _activeCategory;

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxSheetHeight),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const SizedBox(height: 10),
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.borderColor(context),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              _buildHeader(context, activeCategory),
              const Divider(height: 1),
              Flexible(
                fit: FlexFit.loose,
                child: activeCategory == null
                    ? _buildCategoriesList(context)
                    : _buildOptionsList(context, activeCategory),
              ),
              const Divider(height: 1),
              _buildFooter(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    DrillDownFilterCategory? activeCategory,
  ) {
    final headingColor = AppTheme.headingColor(context);
    if (activeCategory == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 8, 8),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: headingColor,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Cerrar',
              constraints: const BoxConstraints(
                minWidth: AppTheme.minTapTarget,
                minHeight: AppTheme.minTapTarget,
              ),
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 8),
      child: Row(
        children: <Widget>[
          TextButton.icon(
            key: const ValueKey<String>('filter-sheet-back'),
            onPressed: _goBack,
            style: TextButton.styleFrom(
              minimumSize: const Size(
                AppTheme.minTapTarget,
                AppTheme.minTapTarget,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            icon: const Icon(Icons.chevron_left_rounded, size: 22),
            label: const Text('Atrás'),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              activeCategory.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: headingColor,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Cerrar',
            constraints: const BoxConstraints(
              minWidth: AppTheme.minTapTarget,
              minHeight: AppTheme.minTapTarget,
            ),
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoriesList(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView.separated(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(vertical: 6),
      itemCount: widget.categories.length,
      separatorBuilder: (_, _) => const Divider(height: 1, indent: 16),
      itemBuilder: (context, index) {
        final category = widget.categories[index];
        final currentVal = _draft[category.id];
        final currentLabel = category.labelForValue(currentVal);
        final isSelected = currentVal != null;

        return InkWell(
          key: ValueKey<String>('filter-category-${category.id}'),
          onTap: () => _openCategory(category.id),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          category.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary(context),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          currentLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight:
                                isSelected ? FontWeight.w600 : FontWeight.w400,
                            color: isSelected
                                ? scheme.primary
                                : AppTheme.textMuted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: AppTheme.textMuted(context),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildOptionsList(
    BuildContext context,
    DrillDownFilterCategory category,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = AppTheme.isDark(context);
    final selectedValue = _draft[category.id];
    final showSearch = category.searchable &&
        category.options.length >= category.searchThreshold;
    final normalizedQuery = _searchQuery.trim().toLowerCase();
    final filteredOptions = normalizedQuery.isEmpty
        ? category.options
        : category.options
            .where(
              (option) => option.label.toLowerCase().contains(normalizedQuery),
            )
            .toList(growable: false);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showSearch)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: TextField(
              key: ValueKey<String>('filter-search-${category.id}'),
              controller: _searchController,
              decoration: InputDecoration(
                hintText: category.searchHint,
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _searchQuery.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Limpiar búsqueda',
                        constraints: const BoxConstraints(
                          minWidth: AppTheme.minTapTarget,
                          minHeight: AppTheme.minTapTarget,
                        ),
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      ),
                isDense: true,
              ),
              onChanged: (value) => setState(() => _searchQuery = value),
            ),
          ),
        Flexible(
          fit: FlexFit.loose,
          child: filteredOptions.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Sin resultados',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AppTheme.textMuted(context),
                    ),
                  ),
                )
              : ListView.builder(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  itemCount: filteredOptions.length,
                  itemBuilder: (context, index) {
                    final option = filteredOptions[index];
                    final isSelected = selectedValue == option.value;
                    final rowColor = isSelected
                        ? (isDark
                            ? AppTheme.darkPrimarySoft
                            : AppTheme.brandPrimarySoft)
                        : Colors.transparent;

                    return Material(
                      color: rowColor,
                      child: InkWell(
                        key: ValueKey<String>(
                          'filter-option-${category.id}-${option.value ?? 'all'}',
                        ),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _draft[category.id] = option.value;
                          });
                        },
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            child: Row(
                              children: <Widget>[
                                if (option.accentColor != null) ...<Widget>[
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: option.accentColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                ],
                                Expanded(
                                  child: Text(
                                    option.label,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: isSelected
                                          ? scheme.primary
                                          : AppTheme.textPrimary(context),
                                    ),
                                  ),
                                ),
                                if (option.count != null) ...<Widget>[
                                  const SizedBox(width: 8),
                                  Text(
                                    '${option.count}',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: isSelected
                                          ? scheme.primary
                                          : AppTheme.textMuted(context),
                                    ).tabular,
                                  ),
                                ],
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 22,
                                  child: isSelected
                                      ? Icon(
                                          Icons.check_rounded,
                                          size: 20,
                                          color: scheme.primary,
                                        )
                                      : null,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildFooter(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: OutlinedButton(
              key: const ValueKey<String>('filter-sheet-clear'),
              onPressed: _hasAnySelection ? _clearAll : null,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(
                  AppTheme.minTapTarget,
                  AppTheme.minTapTarget,
                ),
              ),
              child: const Text('Limpiar'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ElevatedButton(
              key: const ValueKey<String>('filter-sheet-apply'),
              onPressed: _apply,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(
                  AppTheme.minTapTarget,
                  AppTheme.minTapTarget,
                ),
              ),
              child: const Text('Aplicar'),
            ),
          ),
        ],
      ),
    );
  }
}
