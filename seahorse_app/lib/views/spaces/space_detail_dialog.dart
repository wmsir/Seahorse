import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/constants.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_feedback.dart';
import '../../core/utils/formatters.dart';
import '../../models/order_model.dart';
import '../../models/product_model.dart';
import '../../models/space_model.dart';
import '../../providers/space_provider.dart';
import '../../providers/store_provider.dart';
import '../../providers/cashier_provider.dart';
import '../../providers/appointment_provider.dart';
import '../cashier/checkout_dialog.dart';
import 'open_space_sheet.dart';
import 'append_item_sheet.dart';

class SpaceDetailDialog extends StatefulWidget {
  final SpaceModel space;

  const SpaceDetailDialog({Key? key, required this.space}) : super(key: key);

  @override
  State<SpaceDetailDialog> createState() => _SpaceDetailDialogState();
}

class _SpaceDetailDialogState extends State<SpaceDetailDialog> {
  bool _isLoadingCheckout = false;
  bool _isCleaning = false;

  Future<void> _startCheckout() async {
    if (_isLoadingCheckout) return;
    setState(() => _isLoadingCheckout = true);

    final space = widget.space;
    final cashier = context.read<CashierProvider>();
    cashier.clearCart();
    cashier.bindSpace(
      spaceId: space.id,
      sessionId: space.currentSessionId,
      spaceCode: space.spaceCode,
      spaceName: space.spaceName,
      customerName: space.currentCustomerName,
      customerPhone: space.currentCustomerPhone,
    );

    List<OrderLineItem> loadedItems = [];
    if (space.currentSessionId != null && space.currentSessionId! > 0) {
      try {
        final res = await ApiClient().dio.get('/session/${space.currentSessionId}/detail');
        if (res.statusCode == 200 && res.data != null) {
          final raw = res.data;
          final detail = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
          if (detail is Map && detail['lineItems'] is List) {
            final rawList = detail['lineItems'] as List;
            loadedItems = rawList
                .map((it) => Map<String, dynamic>.from(it as Map))
                .where((m) => (m['status']?.toString() ?? 'ACTIVE').toUpperCase() != 'CANCELLED')
                .map((m) {
              return OrderLineItem(
                id: int.tryParse(m['productId']?.toString() ?? '0') ?? 9999,
                title: m['productName']?.toString() ?? '${space.spaceName} 消费项',
                price: double.tryParse(m['price']?.toString() ?? '0') ?? 0.0,
                quantity: int.tryParse(m['quantity']?.toString() ?? '1') ?? 1,
                type: m['productType']?.toString() ?? 'SERVICE',
              );
            }).toList();
          }
        }
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() => _isLoadingCheckout = false);

    if (loadedItems.isNotEmpty) {
      cashier.setCartItemsFromSession(loadedItems);
    } else if (space.currentBillAmount > 0) {
      cashier.addToCart(ProductModel(
        id: 9999,
        productCode: 'SRV_BILL_${space.spaceCode}',
        title: '${space.spaceName} · 在场消费账单',
        price: space.currentBillAmount,
        category: '消费结算',
        type: 'SERVICE',
        durationMinutes: 60,
      ));
    } else {
      AppFeedback.warning(context, '当前房台尚未录入消费项目，请先点击左侧「追加项目」后再结账');
      return;
    }

    final hostContext = Navigator.of(context).context;
    Navigator.pop(context);
    showDialog(
      context: hostContext,
      builder: (_) => const CheckoutDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final space = widget.space;
    final store = context.read<StoreProvider>();
    final spaceProv = context.read<SpaceProvider>();
    final surface = context.appSurface;
    final isDark = context.isDarkTheme;
    final accentPrimary = isDark ? AppColors.primaryLight : AppColors.primary;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 头部
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: space.status.primaryColor.withOpacity(isDark ? 0.22 : 0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            space.spaceCode,
                            style: TextStyle(
                              color: isDark ? Color.lerp(space.status.primaryColor, Colors.white, 0.35) : space.status.primaryColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            space.spaceName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: surface.textPrimary),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: (_isLoadingCheckout || _isCleaning) ? null : () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(height: 18),

              // 基础信息
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('所在区域：${space.floorZone}', style: TextStyle(fontSize: 13, color: surface.textSecondary)),
                  Text('容纳能力：${space.capacity} 人', style: TextStyle(fontSize: 13, color: surface.textSecondary)),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '配套设施：${space.facilities.isNotEmpty ? space.facilities.join(' · ') : '标准服务配置'}',
                style: TextStyle(fontSize: 12, color: surface.textMuted),
              ),
              const SizedBox(height: 14),

              // 动态状态区域
              if (space.status == SpaceStatus.occupied) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(isDark ? 0.14 : 0.06),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.primary.withOpacity(isDark ? 0.32 : 0.2)),
                  ),
                  child: Column(
                    children: [
                      _infoRow(surface, '当前在场顾客', '${space.currentCustomerName ?? '在场顾客'} (${Formatters.maskPhone(space.currentCustomerPhone)})'),
                      const SizedBox(height: 8),
                      _infoRow(surface, '当前服务技师', space.currentTechnicianName ?? '未指定'),
                      const SizedBox(height: 8),
                      _infoRow(
                        surface,
                        '已服务时长',
                        '${space.servedMinutes} 分钟',
                        valueColor: isDark ? const Color(0xFF38BDF8) : AppColors.info,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('当前消费账单', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: surface.textSecondary)),
                          Text(
                            Formatters.currency(space.currentBillAmount),
                            style: TextStyle(
                              color: accentPrimary,
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // 结账收银与加项操作按钮
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.add_shopping_cart, size: 16),
                        label: const Text('追加项目'),
                        onPressed: _isLoadingCheckout
                            ? null
                            : () async {
                                final hostContext = Navigator.of(context).context;
                                final storeId = store.currentStoreId;
                                Navigator.pop(context);
                                final res = await showModalBottomSheet<bool>(
                                  context: hostContext,
                                  isScrollControlled: true,
                                  backgroundColor: Colors.transparent,
                                  builder: (_) => AppendItemSheet(space: space),
                                );
                                if (res == true && hostContext.mounted) {
                                  spaceProv.loadSpaces(storeId);
                                }
                              },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        icon: _isLoadingCheckout
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.point_of_sale, size: 16),
                        label: Text(_isLoadingCheckout ? '加载账单...' : '结账收银'),
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                        onPressed: _isLoadingCheckout ? null : _startCheckout,
                      ),
                    ),
                  ],
                ),
              ] else if (space.status == SpaceStatus.dirty) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withOpacity(isDark ? 0.16 : 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.cleaning_services_rounded, color: AppColors.warning),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '上一位客人已离场结账，请完成台面整理与消毒复位后恢复接客。',
                          style: TextStyle(fontSize: 13, color: surface.textPrimary),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    icon: _isCleaning
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.check_circle_outline),
                    label: Text(_isCleaning ? '正在复位...' : '已完成消毒打扫 · 一键恢复空闲'),
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.success),
                    onPressed: _isCleaning
                        ? null
                        : () async {
                            setState(() => _isCleaning = true);
                            final ok = await spaceProv.cleanAndResetSpace(store.currentStoreId, space.id);
                            if (!mounted) return;
                            if (ok) {
                              Navigator.pop(context);
                              AppFeedback.success(context, '【${space.spaceName}】已打扫完毕，恢复空闲可接客');
                            } else {
                              setState(() => _isCleaning = false);
                              AppFeedback.error(context, '清台复位失败，请确认账单已结清后重试');
                            }
                          },
                  ),
                ),
              ] else ...[
                Text(
                  '当前处于空闲待命状态，支持一键开台入座或接入预约顾客。',
                  style: TextStyle(color: surface.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.flash_on, size: 17),
                        label: const Text('一键开台'),
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                        onPressed: () {
                          final hostContext = Navigator.of(context).context;
                          final storeId = store.currentStoreId;
                          Navigator.pop(context);
                          showModalBottomSheet(
                            context: hostContext,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (_) => OpenSpaceSheet(space: space),
                          ).then((val) {
                            if (val == true) {
                              spaceProv.loadSpaces(storeId);
                            }
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_month, size: 17),
                        label: const Text('接入预约'),
                        onPressed: () {
                          final hostContext = Navigator.of(context).context;
                          final storeId = store.currentStoreId;
                          Navigator.pop(context);
                          _showAssignAppointmentDialog(hostContext, space, storeId);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('关闭'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(AppSurfaceTokens surface, String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: surface.textSecondary)),
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: valueColor ?? surface.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }

  void _showAssignAppointmentDialog(BuildContext context, SpaceModel space, String storeId) async {
    final aptProv = context.read<AppointmentProvider>();
    final spaceProv = context.read<SpaceProvider>();
    await aptProv.loadAppointments(storeId);
    final pendingList = aptProv.appointments.where((a) => a.status == AppointmentStatus.pending).toList();

    if (!context.mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('接入预约 · ${space.spaceName}'),
        content: SizedBox(
          width: double.maxFinite,
          child: pendingList.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text('当前暂无待到店预约顾客，建议直接点击「一键开台」。'),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  itemCount: pendingList.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (ctx, idx) {
                    final apt = pendingList[idx];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(apt.customerName, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('${apt.phone} · ${apt.serviceName}\n预约时间: ${apt.aptTime} · 技师: ${apt.staffName ?? "智能调配"}'),
                      isThreeLine: true,
                      trailing: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          minimumSize: const Size(0, 36),
                        ),
                        child: const Text('办理入座', style: TextStyle(fontSize: 12)),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          final ok = await aptProv.checkIn(
                            apt.id,
                            spaceId: space.id,
                            aptNo: apt.aptNo,
                            storeId: storeId,
                          );
                          if (ok) {
                            await spaceProv.loadSpaces(storeId);
                            if (context.mounted) {
                              AppFeedback.success(context, '顾客【${apt.customerName}】已顺利入座【${space.spaceName}】');
                            }
                          } else if (context.mounted) {
                            AppFeedback.error(context, '接入预约失败，请稍后重试');
                          }
                        },
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('关闭')),
        ],
      ),
    );
  }
}
