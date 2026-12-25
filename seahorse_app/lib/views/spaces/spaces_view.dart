import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_feedback.dart';
import '../../models/space_model.dart';
import '../../providers/space_provider.dart';
import '../../providers/store_provider.dart';
import '../../widgets/app_skeleton.dart';
import '../../widgets/room_card.dart';
import '../../widgets/empty_state.dart';
import 'open_space_sheet.dart';
import 'space_detail_dialog.dart';

class SpacesView extends StatefulWidget {
  const SpacesView({Key? key}) : super(key: key);

  @override
  State<SpacesView> createState() => _SpacesViewState();
}

class _SpacesViewState extends State<SpacesView> {
  final TextEditingController _searchCtrl = TextEditingController();
  final Set<int> _cleaningIds = {};
  String _searchQuery = '';
  String? _lastStoreId;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = context.watch<StoreProvider>();
    final curStoreId = store.currentStoreId;
    if (_lastStoreId != curStoreId) {
      _lastStoreId = curStoreId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<SpaceProvider>().loadSpaces(curStoreId);
        }
      });
    }
  }

  void _openSpace(SpaceModel space) async {
    final result = await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => OpenSpaceSheet(space: space),
    );
    if (result == true && mounted) {
      final storeId = context.read<StoreProvider>().currentStoreId;
      context.read<SpaceProvider>().loadSpaces(storeId);
    }
  }

  void _showDetail(SpaceModel space) {
    showDialog(
      context: context,
      builder: (_) => SpaceDetailDialog(space: space),
    );
  }

  Future<void> _cleanSpace(SpaceProvider spaceProv, String storeId, SpaceModel space) async {
    if (_cleaningIds.contains(space.id)) return;
    setState(() => _cleaningIds.add(space.id));
    try {
      await spaceProv.cleanAndResetSpace(storeId, space.id);
      if (mounted) {
        AppFeedback.success(context, '【${space.spaceName}】已清扫复位，恢复空闲可接客');
      }
    } finally {
      if (mounted) {
        setState(() => _cleaningIds.remove(space.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();
    final spaceProv = context.watch<SpaceProvider>();
    final surface = context.appSurface;
    final isDark = context.isDarkTheme;
    final accentPrimary = isDark ? AppColors.primaryLight : AppColors.primary;

    final query = _searchQuery.trim().toLowerCase();
    final visibleSpaces = spaceProv.filteredSpaces.where((s) {
      if (query.isEmpty) return true;
      return s.spaceName.toLowerCase().contains(query) ||
          s.spaceCode.toLowerCase().contains(query) ||
          s.floorZone.toLowerCase().contains(query) ||
          (s.currentCustomerName?.toLowerCase().contains(query) ?? false) ||
          (s.currentTechnicianName?.toLowerCase().contains(query) ?? false);
    }).toList();

    final hasActiveFilters = spaceProv.selectedStatus != null ||
        spaceProv.selectedZone != 'ALL' ||
        query.isNotEmpty;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        appBar: AppBar(
          title: Text('${store.spaceAlias}动态看板'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: '刷新房态',
              onPressed: () {
                AppFeedback.selection();
                spaceProv.loadSpaces(store.currentStoreId);
              },
            ),
          ],
        ),
        body: Column(
          children: [
            // 搜索 + 状态胶囊 + 楼层筛选区
            Container(
              color: surface.surface,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: '搜索${store.spaceAlias}编号、名称、顾客或技师...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 18),
                              tooltip: '清空搜索',
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
                    ),
                    onChanged: (val) => setState(() => _searchQuery = val),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildStatBadge('全部', spaceProv.spaces.length, null, spaceProv.selectedStatus == null, () {
                          spaceProv.setStatus(null);
                        }),
                        const SizedBox(width: 8),
                        _buildStatBadge('空闲', spaceProv.idleCount, AppColors.success, spaceProv.selectedStatus == SpaceStatus.idle, () {
                          spaceProv.setStatus(spaceProv.selectedStatus == SpaceStatus.idle ? null : SpaceStatus.idle);
                        }),
                        const SizedBox(width: 8),
                        _buildStatBadge('服务中', spaceProv.occupiedCount, AppColors.info, spaceProv.selectedStatus == SpaceStatus.occupied, () {
                          spaceProv.setStatus(spaceProv.selectedStatus == SpaceStatus.occupied ? null : SpaceStatus.occupied);
                        }),
                        const SizedBox(width: 8),
                        _buildStatBadge('待清台', spaceProv.dirtyCount, AppColors.warning, spaceProv.selectedStatus == SpaceStatus.dirty, () {
                          spaceProv.setStatus(spaceProv.selectedStatus == SpaceStatus.dirty ? null : SpaceStatus.dirty);
                        }),
                        const SizedBox(width: 8),
                        _buildStatBadge('维护', spaceProv.maintenanceCount, surface.textMuted, spaceProv.selectedStatus == SpaceStatus.maintenance, () {
                          spaceProv.setStatus(spaceProv.selectedStatus == SpaceStatus.maintenance ? null : SpaceStatus.maintenance);
                        }),
                      ],
                    ),
                  ),
                  if (spaceProv.availableZones.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ChoiceChip(
                            label: const Text('全部区域'),
                            selected: spaceProv.selectedZone == 'ALL',
                            onSelected: (_) {
                              AppFeedback.selection();
                              spaceProv.setZone('ALL');
                            },
                            labelStyle: TextStyle(
                              color: spaceProv.selectedZone == 'ALL' ? accentPrimary : surface.textSecondary,
                              fontWeight: spaceProv.selectedZone == 'ALL' ? FontWeight.w700 : FontWeight.normal,
                            ),
                          ),
                          ...spaceProv.availableZones.map((z) {
                            final isSelected = spaceProv.selectedZone == z;
                            return Padding(
                              padding: const EdgeInsets.only(left: 8.0),
                              child: ChoiceChip(
                                label: Text(z),
                                selected: isSelected,
                                onSelected: (_) {
                                  AppFeedback.selection();
                                  spaceProv.setZone(z);
                                },
                                labelStyle: TextStyle(
                                  color: isSelected ? accentPrimary : surface.textSecondary,
                                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.normal,
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            Divider(height: 1, color: surface.border),

            // 空间卡片列表（手机单列自适应高度防大字号裁剪，平板自适应多列）
            Expanded(
              child: spaceProv.isLoading
                  ? ListView.separated(
                      padding: const EdgeInsets.all(14),
                      itemCount: 4,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, __) => const AppSkeletonCard(height: 132),
                    )
                  : visibleSpaces.isEmpty
                      ? RefreshIndicator(
                          onRefresh: () => spaceProv.loadSpaces(store.currentStoreId),
                          color: AppColors.primary,
                          child: ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.symmetric(vertical: 48),
                            children: [
                              EmptyState(
                                title: '暂无符合条件的${store.spaceAlias}',
                                subtitle: hasActiveFilters ? '可一键重置筛选条件查看全部房态' : '门店尚未配置工位，请在后台完成空间初始化',
                                icon: Icons.meeting_room_outlined,
                                actionLabel: hasActiveFilters ? '重置筛选条件' : null,
                                onAction: hasActiveFilters
                                    ? () {
                                        _searchCtrl.clear();
                                        setState(() => _searchQuery = '');
                                        spaceProv.setStatus(null);
                                        spaceProv.setZone('ALL');
                                      }
                                    : null,
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: () => spaceProv.loadSpaces(store.currentStoreId),
                          color: AppColors.primary,
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              if (constraints.maxWidth < 640) {
                                return ListView.separated(
                                  physics: const AlwaysScrollableScrollPhysics(),
                                  padding: const EdgeInsets.all(14),
                                  itemCount: visibleSpaces.length,
                                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                                  itemBuilder: (ctx, idx) => _buildSpaceCard(visibleSpaces[idx], spaceProv, store.currentStoreId),
                                );
                              }
                              final cols = constraints.maxWidth >= 980 ? 3 : 2;
                              return SingleChildScrollView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.all(16),
                                child: Wrap(
                                  spacing: 12,
                                  runSpacing: 12,
                                  children: visibleSpaces.map((space) {
                                    final itemWidth = (constraints.maxWidth - 32 - 12 * (cols - 1)) / cols;
                                    return SizedBox(
                                      width: itemWidth,
                                      child: _buildSpaceCard(space, spaceProv, store.currentStoreId),
                                    );
                                  }).toList(),
                                ),
                              );
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpaceCard(SpaceModel space, SpaceProvider spaceProv, String storeId) {
    return RoomCard(
      space: space,
      isBusy: _cleaningIds.contains(space.id),
      onTap: () => _showDetail(space),
      onQuickAction: () {
        if (space.status == SpaceStatus.idle) {
          _openSpace(space);
        } else if (space.status == SpaceStatus.dirty) {
          _cleanSpace(spaceProv, storeId, space);
        } else {
          _showDetail(space);
        }
      },
    );
  }

  Widget _buildStatBadge(String label, int count, Color? color, bool isSelected, VoidCallback onTap) {
    final surface = context.appSurface;
    final isDark = context.isDarkTheme;
    final activeColor = color ?? (isDark ? AppColors.primaryLight : AppColors.primary);

    return InkWell(
      onTap: () {
        AppFeedback.selection();
        onTap();
      },
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? activeColor.withOpacity(isDark ? 0.24 : 0.14) : surface.surfaceMuted,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isSelected ? activeColor : surface.border,
            width: isSelected ? 1.2 : 0.9,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (color != null) ...[
              Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 6),
            ],
            Text(label, style: TextStyle(fontSize: 12.5, color: surface.textPrimary, fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal)),
            const SizedBox(width: 4),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: activeColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
