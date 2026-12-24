import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_feedback.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/chinese_date_utils.dart';
import '../../models/dashboard_stats_model.dart';
import '../../services/dashboard_service.dart';
import '../scanner/camera_scanner_view.dart';
import '../../providers/store_provider.dart';
import '../../providers/space_provider.dart';
import '../../providers/appointment_provider.dart';
import '../../widgets/app_skeleton.dart';
import '../../widgets/metric_card.dart';
import '../../widgets/status_badge.dart';
import '../spaces/open_space_sheet.dart';
import '../spaces/space_detail_dialog.dart';
import '../appointments/create_appointment_sheet.dart';
import '../appointments/appointments_view.dart';
import '../members/member_create_dialog.dart';
import '../members/members_view.dart';
import '../cashier/cashier_view.dart';

class DashboardView extends StatefulWidget {
  final Function(int)? onNavigateTab;
  final bool hasCashierTab;

  const DashboardView({
    Key? key,
    this.onNavigateTab,
    this.hasCashierTab = true,
  }) : super(key: key);

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  final DashboardService _dashboardService = DashboardService();
  DashboardStatsModel _stats = DashboardStatsModel();
  bool _isLoadingStats = true;
  DateTime? _lastUpdatedAt;
  String? _lastStoreId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final storeId = context.watch<StoreProvider>().currentStoreId;
    if (_lastStoreId != storeId) {
      _lastStoreId = storeId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _refreshAll(silent: false);
      });
    }
  }

  Future<void> _refreshAll({bool silent = true}) async {
    if (!mounted) return;
    final storeId = context.read<StoreProvider>().currentStoreId;
    await Future.wait([
      _loadDashboardStats(storeId: storeId, showSkeleton: !silent),
      context.read<SpaceProvider>().loadSpaces(storeId),
      context.read<AppointmentProvider>().loadAppointments(storeId),
    ]);
  }

  Future<void> _loadDashboardStats({String? storeId, bool showSkeleton = false}) async {
    if (!mounted) return;
    final targetStoreId = storeId ?? context.read<StoreProvider>().currentStoreId;
    if (showSkeleton && mounted) {
      setState(() => _isLoadingStats = true);
    }
    final stats = await _dashboardService.getStats(storeId: targetStoreId);
    if (mounted) {
      setState(() {
        _stats = stats;
        _isLoadingStats = false;
        _lastUpdatedAt = DateTime.now();
      });
    }
  }

  void _showStoreSwitcher() {
    final storeProv = context.read<StoreProvider>();
    final surface = context.appSurface;
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '切换当前经营门店',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: surface.textPrimary),
                ),
                const SizedBox(height: 12),
                ...storeProv.stores.map((s) {
                  final isSelected = s.storeId == storeProv.currentStoreId;
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    tileColor: isSelected ? AppColors.primary.withOpacity(0.08) : null,
                    leading: Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.primary.withOpacity(0.15) : surface.surfaceMuted,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(s.industry.emoji, style: const TextStyle(fontSize: 18)),
                    ),
                    title: Text(
                      s.storeName,
                      style: TextStyle(
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: surface.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      '${s.industryCategoryName} · ${s.address}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: surface.textMuted),
                    ),
                    trailing: isSelected ? const Icon(Icons.check_circle, color: AppColors.primary) : null,
                    onTap: () async {
                      AppFeedback.selection();
                      Navigator.pop(ctx);
                      await storeProv.switchStore(s.storeId, context: context);
                      if (mounted) {
                        _loadDashboardStats(storeId: s.storeId, showSkeleton: true);
                      }
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openCashier() {
    if (widget.hasCashierTab && widget.onNavigateTab != null) {
      widget.onNavigateTab!(2);
    } else {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const CashierView()));
    }
  }

  void _openAppointments() {
    if (!widget.hasCashierTab && widget.onNavigateTab != null) {
      widget.onNavigateTab!(2);
    } else {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const AppointmentsView()));
    }
  }

  void _handleQuickOpenSpace(SpaceProvider spaceProv) {
    if (spaceProv.spaces.isEmpty) {
      AppFeedback.warning(context, '当前门店尚未加载到可用工位，请稍后刷新重试');
      return;
    }
    final idleSpaces = spaceProv.spaces.where((s) => s.status == SpaceStatus.idle).toList();
    if (idleSpaces.isEmpty) {
      AppFeedback.warning(context, '当前全部工位均在服务或待清台，正在为您跳转房态看板');
      widget.onNavigateTab?.call(1);
      return;
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => OpenSpaceSheet(space: idleSpaces.first),
    ).then((opened) {
      if (opened == true && mounted) {
        _refreshAll(silent: true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<StoreProvider>();
    final spaceProv = context.watch<SpaceProvider>();
    final aptProv = context.watch<AppointmentProvider>();
    final surface = context.appSurface;
    final isDark = context.isDarkTheme;
    final stats = _stats;

    final activeSpaces = spaceProv.spaces.where((s) => s.status == SpaceStatus.occupied).toList();
    final todayPendingApts = aptProv.appointments.where((a) => a.status == AppointmentStatus.pending).take(3).toList();
    final updatedLabel = _lastUpdatedAt != null ? '更新于 ${DateFormat('HH:mm').format(_lastUpdatedAt!)}' : '实时同步中';

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: InkWell(
          onTap: _showStoreSwitcher,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4.0, horizontal: 4.0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(store.currentStore?.industry.emoji ?? '🏬', style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    store.currentStoreName,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: surface.textPrimary),
                  ),
                ),
                Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: surface.textSecondary),
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner_rounded),
            tooltip: '快捷扫码',
            onPressed: _openScanner,
          ),
          IconButton(
            icon: const Icon(Icons.swap_horiz_rounded),
            tooltip: '切换门店',
            onPressed: _showStoreSwitcher,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _refreshAll(silent: true),
        color: AppColors.primary,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 日期与营业状态栏
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  color: surface.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: surface.border),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_today_rounded,
                      size: 16,
                      color: isDark ? AppColors.primaryLight : AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ChineseDateUtils.formatFullChineseDate(DateTime.now()),
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: surface.textPrimary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 1),
                          Text(
                            updatedLabel,
                            style: TextStyle(fontSize: 11, color: surface.textMuted),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.success.withOpacity(isDark ? 0.2 : 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 5),
                          const Text(
                            '营业中',
                            style: TextStyle(color: AppColors.success, fontSize: 11, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // 核心经营 2x2 指标卡（加载中平滑显示骨架屏）
              if (_isLoadingStats)
                Column(
                  children: const [
                    Row(
                      children: [
                        Expanded(child: AppSkeletonCard(height: 102)),
                        SizedBox(width: 10),
                        Expanded(child: AppSkeletonCard(height: 102)),
                      ],
                    ),
                    SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: AppSkeletonCard(height: 102)),
                        SizedBox(width: 10),
                        Expanded(child: AppSkeletonCard(height: 102)),
                      ],
                    ),
                  ],
                )
              else
                Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: MetricCard(
                            title: '今日营业流水',
                            value: Formatters.currency(stats.todayRevenue),
                            subtitle: '已核销 ${stats.todayOrderCount} 笔订单',
                            icon: Icons.payments_outlined,
                            iconColor: AppColors.primary,
                            onTap: _openCashier,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: MetricCard(
                            title: '在场服务履约',
                            value: '${stats.activeSessions} 场在服',
                            subtitle: '待清台 ${spaceProv.dirtyCount} 处',
                            icon: Icons.groups_outlined,
                            iconColor: AppColors.info,
                            onTap: () => widget.onNavigateTab?.call(1),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: MetricCard(
                            title: '在场${store.spaceAlias}',
                            value: '${spaceProv.occupiedCount} / ${spaceProv.spaces.length}',
                            subtitle: '使用率 ${spaceProv.occupancyRate.toStringAsFixed(1)}%',
                            icon: Icons.meeting_room_outlined,
                            iconColor: AppColors.success,
                            onTap: () => widget.onNavigateTab?.call(1),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: MetricCard(
                            title: '会员与提成',
                            value: '${stats.totalMembers} 位会员',
                            subtitle: '今日提成 ${Formatters.currency(stats.todayCommissions)}',
                            icon: Icons.card_membership_outlined,
                            iconColor: AppColors.gold,
                            onTap: () {
                              if (widget.onNavigateTab != null) {
                                widget.onNavigateTab!(3);
                              } else {
                                Navigator.push(context, MaterialPageRoute(builder: (_) => const MembersView()));
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

              const SizedBox(height: 22),

              // 快捷业务操作区
              Text(
                '快捷店务办理',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: surface.textPrimary),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                decoration: BoxDecoration(
                  color: surface.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: surface.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildQuickActionItem(
                        icon: Icons.meeting_room_rounded,
                        label: '快速开台',
                        color: AppColors.primary,
                        onTap: () => _handleQuickOpenSpace(spaceProv),
                      ),
                    ),
                    Expanded(
                      child: _buildQuickActionItem(
                        icon: Icons.event_available_rounded,
                        label: '登记预约',
                        color: AppColors.info,
                        onTap: () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (_) => const CreateAppointmentSheet(),
                          ).then((created) {
                            if (created == true && mounted) {
                              _refreshAll(silent: true);
                            }
                          });
                        },
                      ),
                    ),
                    Expanded(
                      child: _buildQuickActionItem(
                        icon: Icons.point_of_sale_rounded,
                        label: '结账收银',
                        color: AppColors.success,
                        onTap: _openCashier,
                      ),
                    ),
                    Expanded(
                      child: _buildQuickActionItem(
                        icon: Icons.person_add_alt_1_rounded,
                        label: '会员开卡',
                        color: AppColors.gold,
                        onTap: () {
                          showDialog(
                            context: context,
                            builder: (_) => const MemberCreateDialog(),
                          );
                        },
                      ),
                    ),
                    Expanded(
                      child: _buildQuickActionItem(
                        icon: Icons.qr_code_scanner_rounded,
                        label: '扫码盒子',
                        color: const Color(0xFF7C3AED),
                        onTap: _openScanner,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // 在场服务动态实时监控
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '在场服务中 (${activeSpaces.length})',
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: surface.textPrimary),
                  ),
                  TextButton(
                    onPressed: () => widget.onNavigateTab?.call(1),
                    child: const Text('查看全部房态'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (activeSpaces.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                  decoration: BoxDecoration(
                    color: surface.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: surface.border),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_circle_outline_rounded, size: 18, color: surface.textMuted),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '当前暂无服务中工位，全部空闲工位随时可接待',
                          style: TextStyle(fontSize: 13, color: surface.textSecondary),
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...activeSpaces.map((s) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                          leading: Container(
                            width: 42,
                            height: 42,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.info.withOpacity(isDark ? 0.2 : 0.12),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Text(
                              s.spaceCode,
                              style: TextStyle(
                                color: isDark ? const Color(0xFF38BDF8) : AppColors.info,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          title: Text(
                            '${s.spaceName} · ${s.currentCustomerName ?? '在场顾客'}',
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: surface.textPrimary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '技师: ${s.currentTechnicianName ?? '专职技师'} · 已服务 ${s.servedMinutes} 分钟',
                            style: TextStyle(fontSize: 12, color: surface.textSecondary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                Formatters.currency(s.currentBillAmount),
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? AppColors.primaryLight : AppColors.primary,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(Icons.chevron_right_rounded, size: 18, color: surface.textMuted),
                            ],
                          ),
                          onTap: () async {
                            AppFeedback.selection();
                            await showDialog(
                              context: context,
                              builder: (_) => SpaceDetailDialog(space: s),
                            );
                            if (context.mounted) {
                              _refreshAll(silent: true);
                            }
                          },
                        ),
                      ),
                    )),

              const SizedBox(height: 22),

              // 今日待到店预约排班
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '近期预约排班 (${aptProv.pendingCount} 待到店)',
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: surface.textPrimary),
                  ),
                  TextButton(
                    onPressed: _openAppointments,
                    child: const Text('查看完整排班'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (todayPendingApts.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
                  decoration: BoxDecoration(
                    color: surface.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: surface.border),
                  ),
                  child: Column(
                    children: [
                      Text('今日暂无待到店预约排班', style: TextStyle(fontSize: 13, color: surface.textSecondary)),
                      const SizedBox(height: 6),
                      TextButton.icon(
                        icon: const Icon(Icons.add_circle_outline, size: 16),
                        label: const Text('快速登记预约'),
                        onPressed: () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (_) => const CreateAppointmentSheet(),
                          ).then((created) {
                            if (created == true && mounted) {
                              _refreshAll(silent: true);
                            }
                          });
                        },
                      ),
                    ],
                  ),
                )
              else
                ...todayPendingApts.map((a) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                          leading: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                            decoration: BoxDecoration(
                              color: surface.surfaceMuted,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              a.aptTime,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: isDark ? AppColors.primaryLight : AppColors.primaryDark,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          title: Text(
                            '${a.customerName} · ${a.serviceName}',
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: surface.textPrimary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '技师: ${a.staffName ?? '待分配'} · 预留: ${a.spaceName ?? '待排房'}',
                            style: TextStyle(fontSize: 12, color: surface.textSecondary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: StatusBadge(
                            label: a.status.label,
                            textColor: a.status.color,
                            backgroundColor: a.status.bgColor,
                          ),
                          onTap: _openAppointments,
                        ),
                      ),
                    )),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openScanner() async {
    AppFeedback.selection();
    final res = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CameraScannerView(purpose: ScanPurpose.payment)),
    );
    if (res != null && res['success'] == true && mounted) {
      final typeDesc = res['scanType'] ?? (res['isMemberCode'] == true ? '会员专属码' : '条码/付款码');
      AppFeedback.success(context, '扫码识别成功：$typeDesc [${res['code']}]');
    }
  }

  Widget _buildQuickActionItem({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    final surface = context.appSurface;
    final isDark = context.isDarkTheme;
    return InkWell(
      onTap: () {
        AppFeedback.selection();
        onTap();
      },
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: color.withOpacity(isDark ? 0.2 : 0.11),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 23),
            ),
            const SizedBox(height: 7),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: surface.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
