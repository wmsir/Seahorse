import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/constants.dart';
import '../../core/constants/member_level_helper.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_feedback.dart';
import '../../core/utils/formatters.dart';
import '../../models/member_model.dart';
import '../../providers/cashier_provider.dart';
import '../../providers/member_provider.dart';
import '../../providers/store_provider.dart';
import '../../providers/space_provider.dart';
import '../scanner/camera_scanner_view.dart';
import 'receipt_dialog.dart';

class CheckoutDialog extends StatefulWidget {
  const CheckoutDialog({Key? key}) : super(key: key);

  @override
  State<CheckoutDialog> createState() => _CheckoutDialogState();
}

class _CheckoutDialogState extends State<CheckoutDialog> {
  PaymentMethod _selectedMethod = PaymentMethod.wechat;
  MemberModel? _selectedMember;
  TimesCardItem? _selectedTimesCard;
  bool _isSubmitting = false;

  static int _toCents(double val) => (val * 100).round();

  @override
  void initState() {
    super.initState();
    final cashier = context.read<CashierProvider>();
    final memberProv = context.read<MemberProvider>();
    final members = memberProv.members;

    if (members.isNotEmpty) {
      if (cashier.customerPhone != null && cashier.customerPhone!.isNotEmpty) {
        final matches = members.where((m) => m.phone == cashier.customerPhone);
        if (matches.isNotEmpty) {
          _selectedMember = matches.first;
        }
      }

      if (_selectedMember != null) {
        cashier.setDiscountRate(
          _selectedMember!.discountRate,
          productRate: _selectedMember!.productDiscountRate,
        );
        if (_selectedMember!.timesCards.isNotEmpty) {
          _selectedTimesCard = _selectedMember!.timesCards.first;
        }
        if (_selectedMember!.balance >= cashier.payableAmount) {
          _selectedMethod = PaymentMethod.memberCard;
        } else {
          _selectedMethod = PaymentMethod.wechat;
        }
      } else {
        _selectedMethod = PaymentMethod.wechat;
      }
    }
  }

  void _onMemberChanged(MemberModel? member) {
    final cashier = context.read<CashierProvider>();
    if (member == null) {
      cashier.setDiscountRate(1.0);
      setState(() {
        _selectedMember = null;
        _selectedTimesCard = null;
        if (_selectedMethod == PaymentMethod.memberCard ||
            _selectedMethod == PaymentMethod.timesCard) {
          _selectedMethod = PaymentMethod.wechat;
        }
      });
      return;
    }
    cashier.setDiscountRate(
      member.discountRate,
      productRate: member.productDiscountRate,
    );
    final updatedPayableCents = _toCents(cashier.payableAmount);
    setState(() {
      _selectedMember = member;
      if (member.timesCards.isNotEmpty) {
        _selectedTimesCard = member.timesCards.first;
      } else {
        _selectedTimesCard = null;
      }
      if (_toCents(member.balance) >= updatedPayableCents) {
        _selectedMethod = PaymentMethod.memberCard;
      } else if (_selectedMethod == PaymentMethod.memberCard) {
        _selectedMethod = PaymentMethod.wechat;
      }
    });
  }

  void _confirmCheckout() async {
    if (_isSubmitting) return;
    final cashier = context.read<CashierProvider>();
    final store = context.read<StoreProvider>();
    final spaceProv = context.read<SpaceProvider>();
    final paidAmount = cashier.payableAmount;
    final paidCents = _toCents(paidAmount);

    // 会员余额扣减判断
    if (_selectedMethod == PaymentMethod.memberCard) {
      if (_selectedMember == null) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('未选择扣款会员'),
            content: const Text('当前为散客结算，尚未绑定会员卡。请在上方选择结算会员，或改用微信/支付宝/现金结账。'),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  setState(() => _selectedMethod = PaymentMethod.wechat);
                },
                child: const Text('改用微信支付'),
              ),
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('好的')),
            ],
          ),
        );
        return;
      }
      if (_toCents(_selectedMember!.balance) < paidCents) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('会员卡内储值余额不足'),
            content: Text('会员【${_selectedMember!.name}】当前储值可用余额为 ${Formatters.currency(_selectedMember!.balance)}，本次应付 ${Formatters.currency(paidAmount)}。\n请选择其他支付方式或前往会员中心充值。'),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  setState(() => _selectedMethod = PaymentMethod.wechat);
                },
                child: const Text('改用微信支付'),
              ),
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('我知道了')),
            ],
          ),
        );
        return;
      }
    }

    // 次卡抵扣判断
    if (_selectedMethod == PaymentMethod.timesCard) {
      if (_selectedTimesCard == null || _selectedTimesCard!.remainingCount <= 0) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('次卡无可用次数'),
            content: const Text('当前会员暂无可抵扣的有效次卡，请选择其他支付方式。'),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  setState(() => _selectedMethod = PaymentMethod.wechat);
                },
                child: const Text('改用微信支付'),
              ),
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('好的')),
            ],
          ),
        );
        return;
      }
    }

    final memberProv = context.read<MemberProvider>();
    final hadSelectedSpace = cashier.selectedSpaceId != null;

    setState(() => _isSubmitting = true);
    late final dynamic order;
    try {
      order = await cashier.checkout(
        storeId: store.currentStoreId,
        paymentMethod: _selectedMethod,
        memberId: _selectedMember?.id,
        customerName: _selectedMember?.name ?? cashier.customerName,
        customerPhone: _selectedMember?.phone ?? cashier.customerPhone,
        timeCardNo: _selectedMethod == PaymentMethod.timesCard ? _selectedTimesCard?.cardNo : null,
        timeCardSkuId: _selectedMethod == PaymentMethod.timesCard ? _selectedTimesCard?.skuId : null,
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('结算未完成'),
            content: Text(e.toString().replaceAll('Exception: ', '')),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('我知道了')),
            ],
          ),
        );
      }
      return;
    }

    try {
      if (_selectedMethod == PaymentMethod.memberCard && _selectedMember != null) {
        final nextCents = (_toCents(_selectedMember!.balance) - paidCents).clamp(0, 1 << 30);
        final nextBalance = nextCents / 100.0;
        _selectedMember!.balance = nextBalance;
        memberProv.updateMemberBalance(_selectedMember!.id, nextBalance);
      }
      if (_selectedMethod == PaymentMethod.timesCard && _selectedMember != null && _selectedTimesCard != null) {
        memberProv.loadMembers(storeId: store.currentStoreId, tenantId: store.currentStore?.tenantId);
      } else {
        memberProv.loadMembers(storeId: store.currentStoreId, tenantId: store.currentStore?.tenantId);
      }
      // 重新拉取服务端最新商品库存数据，保证云端与本地状态一致
      cashier.loadProducts(storeId: store.currentStoreId);

      // 结算完成后同步刷新房态（保持后端落盘的 DIRTY 待清台复位状态，供店员清扫后手动复位）
      if (hadSelectedSpace) {
        await spaceProv.loadSpaces(store.currentStoreId);
      }

      if (mounted) {
        Navigator.pop(context);
        showDialog(
          context: context,
          builder: (_) => ReceiptDialog(
            order: order,
            storeName: store.currentStoreName,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _scanToPay() async {
    final cashier = context.read<CashierProvider>();
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CameraScannerView(
          purpose: ScanPurpose.payment,
          orderAmount: cashier.payableAmount,
        ),
      ),
    );

    if (result != null && mounted) {
      final paymentType = result['paymentType'] as String?;
      if (paymentType == 'wechat') {
        setState(() => _selectedMethod = PaymentMethod.wechat);
      } else if (paymentType == 'alipay') {
        setState(() => _selectedMethod = PaymentMethod.alipay);
      }
      AppFeedback.success(
        context,
        '已成功扫描${paymentType == "alipay" ? "支付宝" : "微信"}付款码 [${result["barcode"]}]，立即发起结算！',
      );
      _confirmCheckout();
    }
  }

  void _showLevelRulesModal() {
    showDialog(
      context: context,
      builder: (ctx) {
        final surface = ctx.appSurface;
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.workspace_premium, color: Color(0xFFD97706)),
              SizedBox(width: 8),
              Flexible(
                child: Text('会员晋升阶梯规则', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: MemberLevelHelper.standardRules.map((rule) {
                  final isCurrent = _selectedMember != null && _selectedMember!.points >= rule.threshold;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isCurrent
                          ? (isDark ? const Color(0xFF451A03).withOpacity(0.5) : const Color(0xFFFEF3C7))
                          : surface.surfaceMuted,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isCurrent ? const Color(0xFFF59E0B) : surface.border,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                rule.levelName,
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: surface.textPrimary),
                              ),
                              Text(
                                '门槛: ${rule.threshold}分 · ${rule.discount}',
                                style: TextStyle(fontSize: 11, color: surface.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        if (isCurrent)
                          const Text('✓ 已达标', style: TextStyle(fontSize: 10.5, color: AppColors.success, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('好的')),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final cashier = context.watch<CashierProvider>();
    final members = context.watch<MemberProvider>().members;
    final surface = context.appSurface;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('移动结账收银', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: surface.textPrimary)),
                    IconButton(
                      icon: Icon(Icons.close, color: surface.textSecondary),
                      onPressed: _isSubmitting ? null : () => Navigator.pop(context),
                    ),
                  ],
                ),
                const Divider(height: 16),

                // 金额总览卡片
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(isDark ? 0.14 : 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.primary.withOpacity(isDark ? 0.35 : 0.2)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('消费原价合计：', style: TextStyle(color: surface.textSecondary, fontSize: 13)),
                          Text(
                            Formatters.currency(cashier.rawTotalAmount),
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: surface.textPrimary,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      if (cashier.discountAmount > 0) ...[
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '会员立减 (${((_selectedMember?.discountRate ?? 1.0) * 10).toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '')}折起)：',
                              style: const TextStyle(color: AppColors.error, fontSize: 13),
                            ),
                            Text(
                              '-${Formatters.currency(cashier.discountAmount)}',
                              style: const TextStyle(
                                color: AppColors.error,
                                fontWeight: FontWeight.bold,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ],
                      const Divider(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text('应付结算金额：', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: surface.textPrimary)),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            Formatters.currency(cashier.payableAmount),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 关联会员选择 (支持随时切回散客结账)
                Text('消费结算会员：', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: surface.textPrimary)),
                const SizedBox(height: 6),
                DropdownButtonFormField<MemberModel?>(
                  value: _selectedMember,
                  isExpanded: true,
                  items: [
                    const DropdownMenuItem<MemberModel?>(
                      value: null,
                      child: Text('散客结账 (不绑定会员)'),
                    ),
                    ...members.map((m) {
                      return DropdownMenuItem<MemberModel?>(
                        value: m,
                        child: Text(
                          '${m.name} (${m.levelName} · 余${Formatters.currency(m.balance)})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }),
                  ],
                  onChanged: _onMemberChanged,
                ),

                if (_selectedMember != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF451A03).withOpacity(0.32) : const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isDark ? const Color(0xFFF59E0B).withOpacity(0.4) : const Color(0xFFFED7AA),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  const Text('👑', style: TextStyle(fontSize: 13)),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      '${_selectedMember!.levelName} (当前: ${_selectedMember!.points}分)',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                        color: isDark ? const Color(0xFFFDE68A) : const Color(0xFF78350F),
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            InkWell(
                              onTap: _showLevelRulesModal,
                              child: const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                child: Text('规则 >', style: TextStyle(fontSize: 11.5, color: Color(0xFFD97706), fontWeight: FontWeight.w600)),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '本次消费预计积: +${cashier.payableAmount.toInt()} 分',
                              style: const TextStyle(fontSize: 11, color: AppColors.success, fontWeight: FontWeight.w600),
                            ),
                            if (_selectedMember!.nextLevelName != null)
                              Flexible(
                                child: Text(
                                  '距【${_selectedMember!.nextLevelName}】差 ${_selectedMember!.pointsToNext} 分',
                                  style: const TextStyle(fontSize: 11, color: Color(0xFFEA580C), fontWeight: FontWeight.w600),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              )
                            else
                              const Text(
                                '已达黑钻顶峰',
                                style: TextStyle(fontSize: 11, color: Color(0xFFD97706), fontWeight: FontWeight.bold),
                              ),
                          ],
                        ),
                        if (_selectedMember!.nextLevelName != null &&
                            (_selectedMember!.points + cashier.payableAmount.toInt()) >=
                                (_selectedMember!.points + _selectedMember!.pointsToNext)) ...[
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF78350F).withOpacity(0.5) : const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '🎉 结算后预计将晋升为【${_selectedMember!.nextLevelName}】！',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: isDark ? const Color(0xFFFDE68A) : const Color(0xFFB45309),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),

                // 扫码盒子直接收款快捷通道
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ElevatedButton.icon(
                    onPressed: (cashier.cartItems.isEmpty || _isSubmitting) ? null : _scanToPay,
                    icon: const Icon(Icons.qr_code_scanner, color: Colors.white, size: 19),
                    label: const Text(
                      '扫码盒子收款 (微信/支付宝)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF07C160),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),

                // 支付方式选项
                Text('或手动选择结算收款渠道：', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: surface.textPrimary)),
                const SizedBox(height: 8),
                ...PaymentMethod.values.map((method) {
                  final isSelected = _selectedMethod == method;
                  return InkWell(
                    onTap: () {
                      AppFeedback.selection();
                      setState(() => _selectedMethod = method);
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                      decoration: BoxDecoration(
                        color: isSelected ? method.color.withOpacity(isDark ? 0.18 : 0.1) : surface.surfaceMuted,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected ? method.color : surface.border,
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(method.icon, color: method.color, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              method.label,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                color: isSelected ? method.color : surface.textPrimary,
                              ),
                            ),
                          ),
                          if (isSelected)
                            Icon(Icons.check_circle, color: method.color, size: 18),
                        ],
                      ),
                    ),
                  );
                }),

                // 若选择次卡抵扣，展示可选次卡
                if (_selectedMethod == PaymentMethod.timesCard) ...[
                  const SizedBox(height: 8),
                  Text('选择核销次卡：', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: surface.textSecondary)),
                  const SizedBox(height: 4),
                  if (_selectedMember != null && _selectedMember!.timesCards.isNotEmpty)
                    DropdownButtonFormField<TimesCardItem>(
                      value: _selectedTimesCard,
                      isExpanded: true,
                      items: _selectedMember!.timesCards.map((c) {
                        return DropdownMenuItem(
                          value: c,
                          child: Text('${c.templateName} (剩余 ${c.remainingCount} 次)'),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedTimesCard = val);
                      },
                    )
                  else
                    Text('当前会员暂无可抵扣次卡', style: TextStyle(color: surface.textMuted, fontSize: 12)),
                ],

                const SizedBox(height: 20),

                // 确认收款结账
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: (cashier.cartItems.isEmpty || _isSubmitting) ? null : _confirmCheckout,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      backgroundColor: AppColors.primary,
                    ),
                    child: _isSubmitting
                        ? const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              ),
                              SizedBox(width: 8),
                              Text('正在提交结算...'),
                            ],
                          )
                        : Text(
                            '确认收款结算 (${Formatters.currency(cashier.payableAmount)})',
                            style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
