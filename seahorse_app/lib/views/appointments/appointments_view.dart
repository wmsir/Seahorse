import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_feedback.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/chinese_date_utils.dart';
import '../../models/appointment_model.dart';
import '../../models/space_model.dart';
import '../../providers/appointment_provider.dart';
import '../../providers/store_provider.dart';
import '../../providers/space_provider.dart';
import '../../widgets/app_skeleton.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/chinese_holiday_calendar_dialog.dart';
import '../../core/utils/phone_caller.dart';
import 'create_appointment_sheet.dart';

class AppointmentsView extends StatefulWidget {
  const AppointmentsView({Key? key}) : super(key: key);

  @override
  State<AppointmentsView> createState() => _AppointmentsViewState();
}

class _AppointmentsViewState extends State<AppointmentsView> {
  final TextEditingController _searchCtrl = TextEditingController();
  final Set<int> _processingIds = {};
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
    final storeId = context.watch<StoreProvider>().currentStoreId;
    if (_lastStoreId != storeId) {
      _lastStoreId = storeId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<AppointmentProvider>().loadAppointments(storeId);
        context.read<SpaceProvider>().loadSpaces(storeId);
      });
    }
  }

  bool _isQuickChip(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(d.year, d.month, d.day);
    final diff = target.difference(today).inDays;
    return diff >= 0 && diff <= 2;
  }

  void _openCreateSheet() async {
    AppFeedback.selection();
    final result = await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const CreateAppointmentSheet(),
    );
    if (result == true && mounted) {
      final storeId = context.read<StoreProvider>().currentStoreId;
      context.read<AppointmentProvider>().loadAppointments(storeId);
    }
  }

  Future<void> _checkInCustomer(AppointmentModel apt) async {
    if (_processingIds.contains(apt.id)) return;
    setState(() => _processingIds.add(apt.id));
    try {
      final store = context.read<StoreProvider>();
      final spaceProv = context.read<SpaceProvider>();
      final aptProv = context.read<AppointmentProvider>();

      SpaceModel? targetSpace;
      if (spaceProv.spaces.isNotEmpty) {
        targetSpace = spaceProv.spaces.firstWhere(
          (s) => s.spaceCode == apt.spaceCode,
          orElse: () => spaceProv.spaces.firstWhere(
            (s) => s.status == SpaceStatus.idle,
            orElse: () => spaceProv.spaces.first,
          ),
        );
      }

      if (targetSpace == null) {
        await spaceProv.loadSpaces(store.currentStoreId);
        if (spaceProv.spaces.isNotEmpty) {
          targetSpace = spaceProv.spaces.first;
        }
      }

      final ok = await aptProv.checkIn(
        apt.id,
        spaceId: targetSpace?.id,
        aptNo: apt.aptNo,
        storeId: store.currentStoreId,
      );

      if (ok) {
        await spaceProv.loadSpaces(store.currentStoreId);
        if (mounted) {
          AppFeedback.success(
            context,
            '顾客【${apt.customerName}】已核销到店并安排入座【${targetSpace?.spaceName ?? "默认展位"}】',
          );
        }
      } else if (mounted) {
        AppFeedback.error(context, '到店接待失败，请检查网络或核对预约记录');
      }
    } finally {
      if (mounted) {
        setState(() => _processingIds.remove(apt.id));
      }
    }
  }

  Future<void> _finishService(AppointmentModel apt) async {
    if (_processingIds.contains(apt.id)) return;
    setState(() => _processingIds.add(apt.id));
    try {
      final storeId = context.read<StoreProvider>().currentStoreId;
      final ok = await context.read<AppointmentProvider>().updateStatus(
            apt.id,
            AppointmentStatus.completed,
            storeId,
            aptNo: apt.aptNo,
          );
      if (mounted) {
        if (ok) {
          AppFeedback.success(context, '预约工单【${apt.aptNo}】已完成服务');
        } else {
          AppFeedback.error(context, '更新预约状态失败，请重试');
        }
      }
    } finally {
      if (mounted) {
        setState(() => _processingIds.remove(apt.id));
      }
    }
  }

  Future<void> _cancelAppointment(AppointmentModel apt) async {
    if (_processingIds.contains(apt.id)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('取消该预约工单？', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Text('确认取消顾客【${apt.customerName}】在 ${apt.aptTime} 的「${apt.serviceName}」预约？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('暂不取消')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确认取消'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _processingIds.add(apt.id));
    try {
      final storeId = context.read<StoreProvider>().currentStoreId;
      final ok = await context.read<AppointmentProvider>().updateStatus(
            apt.id,
            AppointmentStatus.cancelled,
            storeId,
            aptNo: apt.aptNo,
          );
      if (mounted) {
        if (ok) {
          AppFeedback.showToast(context, '已取消【${apt.customerName}】的预约工单', icon: Icons.event_busy_rounded);
        } else {
          AppFeedback.error(context, '取消预约失败，请稍后重试');
        }
      }
    } finally {
      if (mounted) {
        setState(() => _processingIds.remove(apt.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();
    final aptProv = context.watch<AppointmentProvider>();
    final surface = context.appSurface;
    final isDark = context.isDarkTheme;
    final accentPrimary = isDark ? AppColors.primaryLight : AppColors.primary;

    final query = _searchQuery.trim().toLowerCase();
    final visibleAppointments = aptProv.filteredAppointments.where((a) {
      if (query.isEmpty) return true;
      return a.customerName.toLowerCase().contains(query) ||
          a.phone.toLowerCase().contains(query) ||
          a.serviceName.toLowerCase().contains(query) ||
          a.aptNo.toLowerCase().contains(query) ||
          (a.staffName?.toLowerCase().contains(query) ?? false);
    }).toList();

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('预约排班与到店履约'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: '刷新排班',
              onPressed: () {
                AppFeedback.selection();
                aptProv.loadAppointments(store.currentStoreId);
              },
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add_rounded),
          label: const Text('登记新预约', style: TextStyle(fontWeight: FontWeight.w700)),
          onPressed: _openCreateSheet,
        ),
        body: Column(
          children: [
            // 搜索 + 日期快捷栏 + 可横向滚动状态筛选 Tab
            Container(
              color: surface.surface,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: '搜索顾客姓名、手机号、预约单号或服务项...',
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
                        _buildDateChip(ChineseDateUtils.getRelativeFriendlyDate(DateTime.now()), DateTime.now(), aptProv, store.currentStoreId),
                        const SizedBox(width: 8),
                        _buildDateChip(ChineseDateUtils.getRelativeFriendlyDate(DateTime.now().add(const Duration(days: 1))), DateTime.now().add(const Duration(days: 1)), aptProv, store.currentStoreId),
                        const SizedBox(width: 8),
                        _buildDateChip(ChineseDateUtils.getRelativeFriendlyDate(DateTime.now().add(const Duration(days: 2))), DateTime.now().add(const Duration(days: 2)), aptProv, store.currentStoreId),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.calendar_month_rounded, size: 16),
                          label: Text(
                            _isQuickChip(aptProv.selectedDate)
                                ? '节假日日历'
                                : ChineseDateUtils.formatShortChineseDate(aptProv.selectedDate),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: _isQuickChip(aptProv.selectedDate) ? surface.surfaceMuted : AppColors.primary,
                            foregroundColor: _isQuickChip(aptProv.selectedDate) ? surface.textPrimary : Colors.white,
                            side: BorderSide(
                              color: _isQuickChip(aptProv.selectedDate) ? surface.border : AppColors.primary,
                            ),
                            minimumSize: const Size(0, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                          ),
                          onPressed: () async {
                            final picked = await ChineseHolidayCalendarDialog.show(
                              context,
                              initialDate: aptProv.selectedDate,
                              title: '预约排班与履约 · 中华节假日日历',
                            );
                            if (picked != null) {
                              aptProv.setDate(picked, store.currentStoreId);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildStatusTab('全部 (${aptProv.appointments.length})', null, aptProv, accentPrimary, surface),
                        const SizedBox(width: 8),
                        _buildStatusTab('待到店 (${aptProv.pendingCount})', AppointmentStatus.pending, aptProv, accentPrimary, surface),
                        const SizedBox(width: 8),
                        _buildStatusTab('服务中 (${aptProv.servingCount})', AppointmentStatus.serving, aptProv, accentPrimary, surface),
                        const SizedBox(width: 8),
                        _buildStatusTab('已完成 (${aptProv.completedCount})', AppointmentStatus.completed, aptProv, accentPrimary, surface),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Divider(height: 1, color: surface.border),

            // 预约工单列表
            Expanded(
              child: aptProv.isLoading
                  ? ListView.separated(
                      padding: const EdgeInsets.all(14),
                      itemCount: 4,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, __) => const AppSkeletonCard(height: 148),
                    )
                  : visibleAppointments.isEmpty
                      ? RefreshIndicator(
                          onRefresh: () => aptProv.loadAppointments(store.currentStoreId),
                          color: AppColors.primary,
                          child: ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.symmetric(vertical: 48),
                            children: [
                              EmptyState(
                                title: query.isNotEmpty ? '未找到匹配「$_searchQuery」的预约' : '当日暂无对应预约工单',
                                subtitle: query.isNotEmpty ? '可清空搜索词查看全部排班' : '点击右下角按钮即可快速登记到店新预约',
                                icon: Icons.calendar_today_outlined,
                                actionLabel: query.isNotEmpty ? '清空搜索词' : '登记新预约',
                                onAction: query.isNotEmpty
                                    ? () {
                                        _searchCtrl.clear();
                                        setState(() => _searchQuery = '');
                                      }
                                    : _openCreateSheet,
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: () => aptProv.loadAppointments(store.currentStoreId),
                          color: AppColors.primary,
                          child: ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 88),
                            itemCount: visibleAppointments.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (ctx, idx) {
                              final apt = visibleAppointments[idx];
                              return _buildAppointmentCard(apt);
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDateChip(String label, DateTime date, AppointmentProvider aptProv, String storeId) {
    final surface = context.appSurface;
    final isDark = context.isDarkTheme;
    final accentPrimary = isDark ? AppColors.primaryLight : AppColors.primary;
    final isSelected = aptProv.selectedDate.year == date.year &&
        aptProv.selectedDate.month == date.month &&
        aptProv.selectedDate.day == date.day;

    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) {
        AppFeedback.selection();
        aptProv.setDate(date, storeId);
      },
      labelStyle: TextStyle(
        color: isSelected ? accentPrimary : surface.textSecondary,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.normal,
      ),
    );
  }

  Widget _buildStatusTab(
    String label,
    AppointmentStatus? status,
    AppointmentProvider aptProv,
    Color accentPrimary,
    AppSurfaceTokens surface,
  ) {
    final isSelected = aptProv.filterStatus == status;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: isSelected,
      onSelected: (_) {
        AppFeedback.selection();
        aptProv.setStatusFilter(status);
      },
      labelStyle: TextStyle(
        color: isSelected ? accentPrimary : surface.textSecondary,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.normal,
      ),
    );
  }

  Widget _buildAppointmentCard(AppointmentModel apt) {
    final surface = context.appSurface;
    final isDark = context.isDarkTheme;
    final accentPrimary = isDark ? AppColors.primaryLight : AppColors.primary;
    final isBusy = _processingIds.contains(apt.id);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 头部：预约时间、单号与状态
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(isDark ? 0.2 : 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          apt.aptTime,
                          style: TextStyle(
                            color: accentPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          apt.aptNo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: surface.textMuted),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(
                  label: apt.status.label,
                  textColor: apt.status.color,
                  backgroundColor: apt.status.bgColor,
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 顾客与服务项目
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Icon(Icons.person_outline_rounded, size: 16, color: surface.textSecondary),
                      Text(
                        '${apt.customerName} (${Formatters.maskPhone(apt.phone)})',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: surface.textPrimary),
                      ),
                      if (apt.peopleCount > 1)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(color: surface.surfaceMuted, borderRadius: BorderRadius.circular(6)),
                          child: Text('${apt.peopleCount}人', style: TextStyle(fontSize: 11, color: surface.textSecondary)),
                        ),
                    ],
                  ),
                ),
                if (apt.phone.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.phone_in_talk_rounded, size: 18, color: AppColors.success),
                    tooltip: '拨打电话联系顾客',
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.success.withOpacity(0.12),
                      minimumSize: const Size(36, 36),
                    ),
                    onPressed: () => PhoneCaller.call(context, apt.phone, targetName: apt.customerName),
                  ),
                const SizedBox(width: 6),
                Text(
                  Formatters.currency(apt.servicePrice),
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: accentPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text('项目：${apt.serviceName}', style: TextStyle(fontSize: 13, color: surface.textSecondary)),
            const SizedBox(height: 4),
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                Text('技师：${apt.staffName ?? '未指定'}', style: TextStyle(fontSize: 12, color: surface.textMuted)),
                Text('预留：${apt.spaceName ?? '未分配'}', style: TextStyle(fontSize: 12, color: surface.textMuted)),
              ],
            ),
            if (apt.notes.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('备注：${apt.notes}', style: const TextStyle(fontSize: 12, color: AppColors.gold)),
            ],

            Divider(height: 20, color: surface.borderSubtle),

            // 操作栏
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (apt.status == AppointmentStatus.pending) ...[
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: BorderSide(color: AppColors.error.withOpacity(0.45)),
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onPressed: isBusy ? null : () => _cancelAppointment(apt),
                    child: const Text('取消预约', style: TextStyle(fontSize: 12.5)),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    icon: isBusy
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.login_rounded, size: 16),
                    label: Text(isBusy ? '正在办理...' : '顾客到店 · 开台入座'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      minimumSize: const Size(0, 40),
                    ),
                    onPressed: isBusy ? null : () => _checkInCustomer(apt),
                  ),
                ] else if (apt.status == AppointmentStatus.serving) ...[
                  ElevatedButton.icon(
                    icon: isBusy
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.check_rounded, size: 16),
                    label: Text(isBusy ? '正在提交...' : '完成服务'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success,
                      minimumSize: const Size(0, 40),
                    ),
                    onPressed: isBusy ? null : () => _finishService(apt),
                  ),
                ] else ...[
                  Text(
                    apt.status == AppointmentStatus.cancelled ? '已取消预约' : '已完成履约',
                    style: TextStyle(color: surface.textMuted, fontSize: 12),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
