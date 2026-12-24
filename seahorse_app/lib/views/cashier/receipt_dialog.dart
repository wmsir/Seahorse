import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants/constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_feedback.dart';
import '../../core/utils/formatters.dart';
import '../../models/order_model.dart';

class ReceiptDialog extends StatelessWidget {
  final OrderModel order;
  final String storeName;

  const ReceiptDialog({Key? key, required this.order, required this.storeName}) : super(key: key);

  String _buildShareableReceiptText() {
    final buffer = StringBuffer();
    buffer.writeln('【$storeName】结账收款凭条');
    buffer.writeln('订单编号：${order.orderNo}');
    buffer.writeln('开单时间：${Formatters.dateTime(order.createTime)}');
    if (order.spaceName != null && order.spaceName!.isNotEmpty) {
      buffer.writeln('消费工位：${order.spaceName}');
    }
    if (order.customerName != null && order.customerName!.isNotEmpty) {
      buffer.writeln('消费顾客：${order.customerName} (${Formatters.maskPhone(order.customerPhone)})');
    }
    buffer.writeln('结算方式：${order.paymentMethod.label}');
    buffer.writeln('--- 消费明细 ---');
    for (final item in order.items) {
      buffer.writeln('${item.title} x${item.quantity}  ${Formatters.currency(item.subtotal)}');
    }
    buffer.writeln('----------------');
    if (order.discountAmount > 0) {
      buffer.writeln('原价合计：${Formatters.currency(order.totalAmount)}');
      buffer.writeln('会员优惠：-${Formatters.currency(order.discountAmount)}');
    }
    buffer.writeln('实收金额：${Formatters.currency(order.payableAmount)}');
    return buffer.toString().trim();
  }

  @override
  Widget build(BuildContext context) {
    final surface = context.appSurface;
    final isDark = context.isDarkTheme;
    final accentPrimary = isDark ? AppColors.primaryLight : AppColors.primary;

    return Dialog(
      backgroundColor: surface.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 小票头部
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.success.withOpacity(isDark ? 0.2 : 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 30),
                ),
                const SizedBox(height: 10),
                Text(
                  storeName,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: surface.textPrimary),
                ),
                const SizedBox(height: 3),
                Text('结账收款凭条', style: TextStyle(fontSize: 12.5, color: surface.textSecondary)),
                const Divider(height: 22),

                // 基础信息
                _buildRow(surface, '订单编号', order.orderNo),
                _buildRow(surface, '开单时间', Formatters.dateTime(order.createTime)),
                if (order.spaceName != null && order.spaceName!.isNotEmpty)
                  _buildRow(surface, '消费工位', order.spaceName!),
                if (order.customerName != null && order.customerName!.isNotEmpty)
                  _buildRow(surface, '消费顾客', '${order.customerName} (${Formatters.maskPhone(order.customerPhone)})'),
                _buildRow(surface, '结算通道', order.paymentMethod.label),
                const Divider(height: 20),

                // 消费项目明细
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '消费项目与商品明细',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: surface.textSecondary),
                  ),
                ),
                const SizedBox(height: 8),
                ...order.items.map((i) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${i.title} ×${i.quantity}',
                              style: TextStyle(fontSize: 12.5, color: surface.textPrimary),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            Formatters.currency(i.subtotal),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: surface.textPrimary,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    )),
                const Divider(height: 20),

                // 金额汇总
                _buildRow(surface, '消费原价合计', Formatters.currency(order.totalAmount)),
                if (order.discountAmount > 0)
                  _buildRow(
                    surface,
                    '会员专属折扣优惠',
                    '-${Formatters.currency(order.discountAmount)}',
                    valueColor: AppColors.error,
                  ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('实收金额', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: surface.textPrimary)),
                    Text(
                      Formatters.currency(order.payableAmount),
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        color: accentPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const Divider(height: 22),

                // 尾部提示
                Text(
                  '海马智慧门店 · 感谢您的光临与惠顾\n欢迎再次体验高品质门店服务',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11.5, color: surface.textMuted, height: 1.45),
                ),
                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text('复制凭条'),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: _buildShareableReceiptText()));
                          AppFeedback.success(context, '已复制电子收款凭条，可直接粘贴发给顾客');
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('完成并返回'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRow(AppSurfaceTokens surface, String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: surface.textSecondary)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: valueColor ?? surface.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
