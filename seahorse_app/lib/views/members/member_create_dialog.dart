import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/constants.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/local_storage.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_feedback.dart';
import '../../providers/member_provider.dart';
import '../../providers/store_provider.dart';

class MemberCreateDialog extends StatefulWidget {
  const MemberCreateDialog({Key? key}) : super(key: key);

  @override
  State<MemberCreateDialog> createState() => _MemberCreateDialogState();
}

class _MemberCreateDialogState extends State<MemberCreateDialog> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _balanceCtrl = TextEditingController(text: '0');
  final _giftCtrl = TextEditingController(text: '0');
  String _gender = 'MALE';
  String _level = '普卡会员';
  String _deductMode = 'PROPORTIONAL';
  List<Map<String, dynamic>> _chargeOptions = [];
  int? _selectedOptionId;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadStoreChargeOptions();
  }

  void _loadStoreChargeOptions() async {
    if ((LocalStorage.getString('seahorse_token') ?? '').isEmpty) return;
    try {
      final store = context.read<StoreProvider>();
      final sId = store.currentStoreId;
      final res = await ApiClient().dio.get('/store/register-config', queryParameters: {'storeId': sId});
      if (res.statusCode == 200 && res.data != null) {
        final dynamic raw = res.data;
        final data = (raw is Map && raw.containsKey('data')) ? raw['data'] : raw;
        if (data is Map && data['chargeOptions'] != null) {
          final optRaw = data['chargeOptions'];
          List<dynamic> list = [];
          if (optRaw is String) {
            list = jsonDecode(optRaw) as List<dynamic>;
          } else if (optRaw is List) {
            list = optRaw;
          }
          if (mounted && list.isNotEmpty) {
            setState(() {
              _chargeOptions = list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
            });
          }
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _balanceCtrl.dispose();
    _giftCtrl.dispose();
    super.dispose();
  }

  void _submit() async {
    if (_isSubmitting) return;
    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final balance = double.tryParse(_balanceCtrl.text.trim()) ?? 0.0;
    final gift = double.tryParse(_giftCtrl.text.trim()) ?? 0.0;

    if (name.isEmpty || phone.isEmpty) {
      AppFeedback.warning(context, '请完整填写会员姓名与手机号码');
      return;
    }
    if (!RegExp(r'^1\d{10}$').hasMatch(phone)) {
      AppFeedback.warning(context, '请输入正确的 11 位手机号码');
      return;
    }
    if (balance < 0 || gift < 0) {
      AppFeedback.warning(context, '首充本金与赠送金不能为负数');
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final memberProv = context.read<MemberProvider>();
      final store = context.read<StoreProvider>();
      final m = await memberProv.registerMember(
        name: name,
        phone: phone,
        gender: _gender,
        initialBalance: balance,
        initialGift: gift,
        deductMode: _deductMode,
        levelName: _level,
        storeId: store.currentStoreId,
        tenantId: store.currentStore?.tenantId,
      );

      if (mounted) {
        Navigator.pop(context);
        AppFeedback.success(context, '新会员【${m.name}】(${m.memberNo}) 办理成功并已同步');
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.error(context, '办理会员失败: ${e.toString().replaceFirst('Exception: ', '')}');
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  static const List<String> _supportedLevels = [
    '普卡会员',
    '荣耀银卡',
    '黄金VIP卡',
    'VIP尊享卡',
    '至尊白金卡',
    '黑钻至尊卡',
  ];

  String _normalizeLevel(String raw) {
    final v = raw.trim();
    if (_supportedLevels.contains(v)) return v;
    if (v.contains('DIAMOND') || v.contains('黑钻') || v.contains('钻')) return '黑钻至尊卡';
    if (v.contains('PLATINUM') || v.contains('白金') || v.contains('铂金')) return '至尊白金卡';
    if (v == 'VIP' || v.contains('VIP尊享') || v.contains('尊享')) return 'VIP尊享卡';
    if (v.contains('GOLD') || v.contains('黄金') || v.contains('金')) return '黄金VIP卡';
    if (v.contains('SILVER') || v.contains('银')) return '荣耀银卡';
    return '普卡会员';
  }

  @override
  Widget build(BuildContext context) {
    final surface = context.appSurface;
    final isDark = context.isDarkTheme;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                  Text('新建会员建档', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: surface.textPrimary)),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: _isSubmitting ? null : () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(height: 16),

              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: '会员姓名 / 尊称', prefixIcon: Icon(Icons.person_outline)),
              ),
              const SizedBox(height: 12),

              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: '手机号码 (11位)', prefixIcon: Icon(Icons.phone_outlined)),
              ),
              const SizedBox(height: 12),

              Row(
                children: [
                  Text('性别：', style: TextStyle(fontSize: 14, color: surface.textPrimary)),
                  Radio<String>(
                    value: 'MALE',
                    groupValue: _gender,
                    onChanged: (val) => setState(() => _gender = val!),
                  ),
                  Text('男士', style: TextStyle(color: surface.textPrimary)),
                  Radio<String>(
                    value: 'FEMALE',
                    groupValue: _gender,
                    onChanged: (val) => setState(() => _gender = val!),
                  ),
                  Text('女士', style: TextStyle(color: surface.textPrimary)),
                ],
              ),
              if (_chargeOptions.isNotEmpty) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.card_membership, size: 16, color: AppColors.primary),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        '本店首充方案 (点击直接选用并联动等级)',
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: surface.textPrimary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _chargeOptions.map((opt) {
                    final isSelected = _selectedOptionId == opt['id'];
                    final title = opt['title']?.toString() ?? '方案';
                    final p = (opt['principal'] is num) ? (opt['principal'] as num).toDouble() : (double.tryParse('${opt['principal']}') ?? 0.0);
                    final g = (opt['gift'] is num) ? (opt['gift'] as num).toDouble() : (double.tryParse('${opt['gift']}') ?? 0.0);
                    final lvlName = _normalizeLevel(opt['levelName']?.toString() ?? '普卡会员');
                    return InkWell(
                      onTap: () {
                        setState(() {
                          _selectedOptionId = opt['id'] is int ? opt['id'] as int : int.tryParse('${opt['id']}');
                          _balanceCtrl.text = p.toStringAsFixed(p.truncateToDouble() == p ? 0 : 2);
                          _giftCtrl.text = g.toStringAsFixed(g.truncateToDouble() == g ? 0 : 2);
                          _level = lvlName;
                        });
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary.withOpacity(isDark ? 0.22 : 0.1)
                              : surface.surfaceMuted,
                          border: Border.all(
                            color: isSelected ? AppColors.primary : surface.border,
                            width: isSelected ? 1.5 : 1.0,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isSelected ? (isDark ? AppColors.primaryLight : AppColors.primary) : surface.textPrimary,
                              ),
                            ),
                            Text(
                              p > 0 ? '充￥$p 赠￥$g · $lvlName' : '免费开卡 · $lvlName',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: isSelected ? (isDark ? AppColors.primaryLight : AppColors.primary) : surface.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 12),

              DropdownButtonFormField<String>(
                value: _normalizeLevel(_level),
                isExpanded: true,
                decoration: const InputDecoration(labelText: '初始会员等级', prefixIcon: Icon(Icons.stars_outlined)),
                items: const [
                  DropdownMenuItem(value: '普卡会员', child: Text('普卡会员 (无折扣)')),
                  DropdownMenuItem(value: '荣耀银卡', child: Text('荣耀银卡 (95折 · 300分)')),
                  DropdownMenuItem(value: '黄金VIP卡', child: Text('黄金VIP卡 (90折 · 800分)')),
                  DropdownMenuItem(value: 'VIP尊享卡', child: Text('VIP尊享卡 (88折 · 1200分)')),
                  DropdownMenuItem(value: '至尊白金卡', child: Text('至尊白金卡 (85折 · 2000分)')),
                  DropdownMenuItem(value: '黑钻至尊卡', child: Text('黑钻至尊卡 (80折 · 3500分)')),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _level = val);
                },
              ),
              const SizedBox(height: 8),

              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF064E3B).withOpacity(0.35) : const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: isDark ? const Color(0xFF10B981).withOpacity(0.4) : const Color(0xFFBBF7D0)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.lightbulb_outline, size: 15, color: isDark ? const Color(0xFF34D399) : const Color(0xFF15803D)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '成长晋升：消费每支付1元累积1分，积分达标系统自动平滑升级，永久尊享专属折扣。',
                        style: TextStyle(fontSize: 11, color: isDark ? const Color(0xFFA7F3D0) : const Color(0xFF15803D), height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              TextField(
                controller: _balanceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: '开卡首充本金 (元)', prefixIcon: Icon(Icons.account_balance_wallet_outlined)),
              ),
              const SizedBox(height: 12),

              TextField(
                controller: _giftCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: '首充赠送金 (元)', prefixIcon: Icon(Icons.card_giftcard_outlined)),
              ),
              const SizedBox(height: 14),

              Text('开卡储值扣减策略 *', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: surface.textPrimary)),
              const SizedBox(height: 6),
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text('按本金/赠金比例双轨扣减', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: surface.textPrimary)),
                subtitle: Text('消费时按当前本金与赠送金余额同比例扣除，防赠金套现（推荐）', style: TextStyle(fontSize: 11, color: surface.textSecondary)),
                value: 'PROPORTIONAL',
                groupValue: _deductMode,
                onChanged: (val) => setState(() => _deductMode = val!),
              ),
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text('优先扣减实充本金', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: surface.textPrimary)),
                subtitle: Text('消费时优先扣除实充本金，本金扣减完毕后再扣除赠送金', style: TextStyle(fontSize: 11, color: surface.textSecondary)),
                value: 'PRINCIPAL_FIRST',
                groupValue: _deductMode,
                onChanged: (val) => setState(() => _deductMode = val!),
              ),
              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _isSubmitting
                      ? const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                            SizedBox(width: 8),
                            Text('正在建档同步...', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white)),
                          ],
                        )
                      : const Text('确认办理开卡', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
