import 'package:flutter/material.dart';
import '../core/constants/constants.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/app_feedback.dart';
import '../core/utils/formatters.dart';
import '../models/space_model.dart';
import 'status_badge.dart';

class RoomCard extends StatelessWidget {
  final SpaceModel space;
  final VoidCallback onTap;
  final VoidCallback onQuickAction;
  final bool isBusy;

  const RoomCard({
    Key? key,
    required this.space,
    required this.onTap,
    required this.onQuickAction,
    this.isBusy = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final surface = context.appSurface;
    final isDark = context.isDarkTheme;
    final statusColor = space.status.primaryColor;
    final accentPrimary = isDark ? AppColors.primaryLight : AppColors.primary;

    return Material(
      color: surface.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: space.status == SpaceStatus.occupied
              ? statusColor.withOpacity(isDark ? 0.55 : 0.4)
              : (space.status == SpaceStatus.dirty
                  ? AppColors.warning.withOpacity(isDark ? 0.5 : 0.38)
                  : surface.border),
          width: space.status == SpaceStatus.occupied ? 1.25 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          AppFeedback.selection();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // 头部：编号、名称与状态胶囊
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(isDark ? 0.22 : 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      space.spaceCode,
                      style: TextStyle(
                        color: isDark ? Color.lerp(statusColor, Colors.white, 0.35) : statusColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          space.spaceName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: surface.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${space.floorZone} · 容纳 ${space.capacity} 人',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: surface.textMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(
                    label: space.status.label,
                    textColor: space.status.primaryColor,
                    backgroundColor: space.status.backgroundColor,
                  ),
                ],
              ),

              Divider(height: 20, color: surface.borderSubtle),

              // 中部与底部内容区：根据状态动态呈现
              if (space.status == SpaceStatus.occupied) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.person_outline_rounded, size: 14, color: surface.textSecondary),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  space.currentCustomerName ?? '在场顾客',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: surface.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(Icons.badge_outlined, size: 13.5, color: accentPrimary),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  '技师: ${(space.currentTechnicianName != null && space.currentTechnicianName!.isNotEmpty) ? space.currentTechnicianName! : '专职服务老师'}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12, color: surface.textSecondary),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          Formatters.currency(space.currentBillAmount),
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: accentPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '已上钟 ${space.servedMinutes} 分钟',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: isDark ? const Color(0xFF38BDF8) : AppColors.info,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ] else if (space.status == SpaceStatus.idle) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        space.minConsumeAmount > 0
                            ? '低消门槛: ${Formatters.currency(space.minConsumeAmount)}'
                            : '空闲待命 · 无低消门槛',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: surface.textSecondary),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: isBusy
                          ? null
                          : () {
                              AppFeedback.lightTap();
                              onQuickAction();
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(86, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('立即开台', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ] else if (space.status == SpaceStatus.dirty) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        '已离场 · 待清扫消毒翻台',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: isDark ? const Color(0xFFFBBF24) : AppColors.gold,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton(
                      onPressed: isBusy
                          ? null
                          : () {
                              AppFeedback.lightTap();
                              onQuickAction();
                            },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.success,
                        side: const BorderSide(color: AppColors.success),
                        minimumSize: const Size(86, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: isBusy
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.success),
                            )
                          : const Text('一键清台', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ] else ...[
                Row(
                  children: [
                    Icon(Icons.build_outlined, size: 15, color: surface.textMuted),
                    const SizedBox(width: 6),
                    Text(
                      '设备检修维护中，暂不开放接客',
                      style: TextStyle(fontSize: 12.5, color: surface.textMuted),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
