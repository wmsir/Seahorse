import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/constants/constants.dart';
import '../../core/constants/member_level_helper.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_feedback.dart';
import '../../core/utils/formatters.dart';
import '../../models/member_model.dart';
import '../../providers/member_provider.dart';
import '../../providers/store_provider.dart';
import '../../widgets/app_skeleton.dart';
import '../../widgets/empty_state.dart';
import '../scanner/camera_scanner_view.dart';
import 'member_create_dialog.dart';
import 'member_recharge_dialog.dart';
import 'member_detail_dialog.dart';
import '../../core/utils/phone_caller.dart';

class MembersView extends StatefulWidget {
  const MembersView({Key? key}) : super(key: key);

  @override
  State<MembersView> createState() => _MembersViewState();
}

class _MembersViewState extends State<MembersView> {
  final _searchCtrl = TextEditingController();
  String _selectedTier = 'ALL';
  String? _lastStoreId;
  StoreProvider? _storeProvider;
  Timer? _searchDebounce;

  static const List<Map<String, String>> _tierFilters = [
    {'key': 'ALL', 'label': '全部会员'},
    {'key': 'DIAMOND', 'label': '黑钻'},
    {'key': 'PLATINUM', 'label': '白金'},
    {'key': 'VIP', 'label': '尊享VIP'},
    {'key': 'GOLD', 'label': '黄金'},
    {'key': 'SILVER', 'label': '银卡'},
    {'key': 'REGULAR', 'label': '普卡'},
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final store = context.read<StoreProvider>();
      _storeProvider = store;
      _lastStoreId = store.currentStoreId;
      store.addListener(_onStoreChanged);
      context.read<MemberProvider>().loadMembers(
        storeId: store.currentStoreId,
        tenantId: store.currentStore?.tenantId,
      );
    });
  }

  void _onStoreChanged() {
    if (!mounted || _storeProvider == null) return;
    final curStoreId = _storeProvider!.currentStoreId;
    if (_lastStoreId != curStoreId) {
      _lastStoreId = curStoreId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _storeProvider == null) return;
        context.read<MemberProvider>().loadMembers(
          query: _searchCtrl.text.trim(),
          storeId: curStoreId,
          tenantId: _storeProvider!.currentStore?.tenantId,
        );
      });
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _storeProvider?.removeListener(_onStoreChanged);
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _matchesTier(MemberModel m) {
    if (_selectedTier == 'ALL') return true;
    final raw = m.rawLevel.toUpperCase();
    final name = m.levelName;
    switch (_selectedTier) {
      case 'DIAMOND':
        return raw.contains('DIAMOND') || name.contains('钻') || name.contains('黑金');
      case 'PLATINUM':
        return raw.contains('PLATINUM') || name.contains('白金') || name.contains('铂金');
      case 'VIP':
        return (raw == 'VIP' || (raw.contains('VIP') && !raw.contains('GOLD')) || name.contains('尊享')) &&
            !name.contains('钻') &&
            !name.contains('白金');
      case 'GOLD':
        return raw.contains('GOLD') || (name.contains('金') && !name.contains('白金') && !name.contains('黑金'));
      case 'SILVER':
        return raw.contains('SILVER') || name.contains('银');
      case 'REGULAR':
        return !raw.contains('DIAMOND') &&
            !raw.contains('PLATINUM') &&
            !raw.contains('GOLD') &&
            !raw.contains('SILVER') &&
            raw != 'VIP' &&
            !name.contains('钻') &&
            !name.contains('金') &&
            !name.contains('银') &&
            !name.contains('尊享');
      default:
        return true;
    }
  }

  void _openCreateMemberDialog() {
    AppFeedback.selection();
    showDialog(
      context: context,
      builder: (_) => const MemberCreateDialog(),
    );
  }

  void _openMemberDetailDialog(MemberModel member) {
    AppFeedback.selection();
    showDialog(
      context: context,
      builder: (_) => MemberDetailDialog(member: member),
    );
  }

  void _openRechargeDialog(MemberModel member) {
    AppFeedback.selection();
    showDialog(
      context: context,
      builder: (_) => MemberRechargeDialog(member: member),
    );
  }

  MemberLevelStyle _getMemberLevelStyle(String levelName) {
    return MemberLevelHelper.getStyle(levelName);
  }

  void _showMemberQrCodeDialog(MemberModel member) {
    final qrData = 'SEAHORSE:MEMBER:${member.phone}';
    final style = _getMemberLevelStyle(member.levelName);
    final surface = context.appSurface;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
        contentPadding: const EdgeInsets.all(20),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: style.badgeColor.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(style.icon, color: style.badgeColor, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(member.name, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: surface.textPrimary)),
                  Text(
                    '${member.levelName} · ${member.memberNo}',
                    style: TextStyle(fontSize: 12, color: style.badgeColor, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 10, offset: const Offset(0, 4)),
                ],
                border: Border.all(color: style.borderColor.withOpacity(0.5), width: 1.5),
              ),
              child: Column(
                children: [
                  QrImageView(
                    data: qrData,
                    version: QrVersions.auto,
                    size: 200.0,
                    eyeStyle: QrEyeStyle(
                      eyeShape: QrEyeShape.square,
                      color: style.badgeColor,
                    ),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '卡号/手机: ${member.phone}',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 1, color: Color(0xFF0F172A)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '跨端通用会员码 · 支持手机端扫码与收银台盒子快速识读',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: surface.textMuted),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  Future<void> _scanMemberCard() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const CameraScannerView(purpose: ScanPurpose.memberLookup),
      ),
    );
    if (result != null) {
      final raw = (result['code'] ?? result['barcode'] ?? '').toString().trim();
      if (raw.isNotEmpty) {
        String cleanCode = raw;
        if (cleanCode.startsWith('SEAHORSE:MEMBER:')) {
          cleanCode = cleanCode.replaceFirst('SEAHORSE:MEMBER:', '');
        }
        _searchCtrl.text = cleanCode;
        if (mounted) {
          setState(() => _selectedTier = 'ALL');
          context.read<MemberProvider>().loadMembers(query: cleanCode);
          AppFeedback.showToast(context, '已识别会员码：$cleanCode，正在检索会员档案', icon: Icons.qr_code_scanner_rounded);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final memberProv = context.watch<MemberProvider>();
    final surface = context.appSurface;
    final isDark = context.isDarkTheme;
    final accentPrimary = isDark ? AppColors.primaryLight : AppColors.primary;

    final visibleMembers = memberProv.members.where(_matchesTier).toList();
    final totalBalance = visibleMembers.fold<double>(0.0, (sum, m) => sum + m.balance);
    final hasFilter = _selectedTier != 'ALL' || _searchCtrl.text.trim().isNotEmpty;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('会员中心与储值次卡'),
          actions: [
            IconButton(
              icon: const Icon(Icons.qr_code_scanner_rounded),
              tooltip: '扫码查会员',
              onPressed: _scanMemberCard,
            ),
            IconButton(
              icon: const Icon(Icons.person_add_alt_1_rounded),
              tooltip: '新增会员',
              onPressed: _openCreateMemberDialog,
            ),
          ],
        ),
        body: Column(
          children: [
            // 搜索栏 + 会员等级快捷筛选 + 资产摘要条
            Container(
              color: surface.surface,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: '搜索会员姓名、手机号或会员卡号...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_searchCtrl.text.isNotEmpty)
                            IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 18),
                              tooltip: '清空搜索',
                              onPressed: () {
                                _searchDebounce?.cancel();
                                _searchCtrl.clear();
                                setState(() {});
                                memberProv.loadMembers();
                              },
                            ),
                          IconButton(
                            icon: Icon(Icons.qr_code_scanner_rounded, size: 20, color: accentPrimary),
                            tooltip: '扫码识别',
                            onPressed: _scanMemberCard,
                          ),
                        ],
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
                    ),
                    onChanged: (val) {
                      setState(() {});
                      _searchDebounce?.cancel();
                      _searchDebounce = Timer(const Duration(milliseconds: 300), () {
                        if (!mounted) return;
                        context.read<MemberProvider>().loadMembers(query: val);
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _tierFilters.map((tf) {
                        final key = tf['key']!;
                        final isSelected = _selectedTier == key;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(tf['label']!, style: const TextStyle(fontSize: 12)),
                            selected: isSelected,
                            onSelected: (_) {
                              AppFeedback.selection();
                              setState(() => _selectedTier = key);
                            },
                            labelStyle: TextStyle(
                              color: isSelected ? accentPrimary : surface.textSecondary,
                              fontWeight: isSelected ? FontWeight.w700 : FontWeight.normal,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  if (!memberProv.isLoading && memberProv.members.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '当前筛选 ${visibleMembers.length} 位会员',
                          style: TextStyle(fontSize: 11.5, color: surface.textMuted),
                        ),
                        Text(
                          '储值合计 ${Formatters.currency(totalBalance)}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isDark ? AppColors.goldLight : AppColors.gold,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            Divider(height: 1, color: surface.border),

            // 会员列表
            Expanded(
              child: memberProv.isLoading
                  ? ListView.separated(
                      padding: const EdgeInsets.all(14),
                      itemCount: 4,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, __) => const AppSkeletonCard(height: 156),
                    )
                  : visibleMembers.isEmpty
                      ? RefreshIndicator(
                          onRefresh: () => memberProv.loadMembers(query: _searchCtrl.text.trim()),
                          color: AppColors.primary,
                          child: ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.symmetric(vertical: 48),
                            children: [
                              EmptyState(
                                title: '未找到匹配会员记录',
                                subtitle: hasFilter ? '可重置筛选条件查看全部会员，或新建会员建档' : '可点击下方按钮快速新建首位门店会员',
                                icon: Icons.people_outline,
                                actionLabel: hasFilter ? '重置筛选' : '新增会员建档',
                                onAction: hasFilter
                                    ? () {
                                        _searchCtrl.clear();
                                        setState(() => _selectedTier = 'ALL');
                                        memberProv.loadMembers();
                                      }
                                    : _openCreateMemberDialog,
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: () => memberProv.loadMembers(query: _searchCtrl.text.trim()),
                          color: AppColors.primary,
                          child: ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(14),
                            itemCount: visibleMembers.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (ctx, idx) {
                              final m = visibleMembers[idx];
                              return _buildMemberCard(m);
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMemberCard(MemberModel member) {
    final style = _getMemberLevelStyle(member.levelName);
    final surface = context.appSurface;
    final appDark = context.isDarkTheme;
    final isDarkCard = style.isDarkCard;

    final cardBg = isDarkCard ? const Color(0xFF0F172A) : surface.surface;
    final titleColor = isDarkCard ? const Color(0xFFFEF3C7) : surface.textPrimary;
    final subColor = isDarkCard ? const Color(0xFF94A3B8) : surface.textMuted;
    final divColor = isDarkCard ? Colors.white12 : surface.borderSubtle;

    return Material(
      color: cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isDarkCard
              ? const Color(0xFFF59E0B)
              : (appDark ? surface.border : style.borderColor.withOpacity(0.55)),
          width: isDarkCard ? 1.4 : 1.1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openMemberDetailDialog(member),
        child: Container(
          decoration: isDarkCard
              ? const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                )
              : null,
          padding: const EdgeInsets.all(14.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 头部：姓名、卡号与差异化等级徽章
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isDarkCard ? const Color(0xFFF59E0B) : style.primaryColor.withOpacity(0.4),
                              width: 1.5,
                            ),
                          ),
                          child: CircleAvatar(
                            radius: 20,
                            backgroundColor: isDarkCard ? const Color(0xFF1E293B) : style.badgeBgColor,
                            child: Text(
                              member.name.isNotEmpty ? member.name.substring(0, 1) : '客',
                              style: TextStyle(
                                color: isDarkCard ? const Color(0xFFFBBF24) : style.badgeTextColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                member.name,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: titleColor,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${member.memberNo} · ${Formatters.maskPhone(member.phone)}',
                                style: TextStyle(fontSize: 12, color: subColor),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (member.phone.isNotEmpty) ...[
                    IconButton(
                      icon: const Icon(Icons.phone_in_talk_rounded, size: 17, color: AppColors.success),
                      tooltip: '呼叫会员电话',
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.success.withOpacity(0.14),
                        minimumSize: const Size(38, 38),
                      ),
                      onPressed: () => PhoneCaller.call(context, member.phone, targetName: member.name),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: style.badgeBgColor,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: style.borderColor, width: 1.1),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(style.icon, size: 13, color: style.badgeTextColor),
                        const SizedBox(width: 4),
                        Text(
                          member.levelName,
                          style: TextStyle(color: style.badgeTextColor, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Divider(height: 20, color: divColor),

              // 资产信息：余额、积分、次卡
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildAssetItem(
                    '卡内储值余额',
                    Formatters.currency(member.balance),
                    isPrimary: true,
                    primaryColor: isDarkCard
                        ? const Color(0xFFF59E0B)
                        : (appDark ? AppColors.primaryLight : style.badgeColor),
                    isDarkCard: isDarkCard,
                    surface: surface,
                  ),
                  Container(width: 1, height: 28, color: divColor),
                  _buildAssetItem('积分资产', '${member.points}', isDarkCard: isDarkCard, surface: surface),
                  Container(width: 1, height: 28, color: divColor),
                  _buildAssetItem('可用次卡', '${member.timesCards.length} 张', isDarkCard: isDarkCard, surface: surface),
                ],
              ),

              // 次卡详情预览
              if (member.timesCards.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDarkCard ? Colors.white.withOpacity(0.06) : surface.surfaceMuted,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: member.timesCards.map((c) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                c.templateName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: isDarkCard ? Colors.white70 : surface.textPrimary),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '剩 ${c.remainingCount}/${c.totalCount} 次',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: isDarkCard ? const Color(0xFFFBBF24) : (appDark ? AppColors.primaryLight : AppColors.primary),
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],

              const SizedBox(height: 12),

              // 快捷操作：详情/编辑 & 出示会员码 & 储值充值
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.edit_note, size: 16),
                    label: const Text('详情'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isDarkCard ? const Color(0xFFCBD5E1) : surface.textPrimary,
                      side: BorderSide(color: isDarkCard ? Colors.white24 : surface.border),
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    ),
                    onPressed: () => _openMemberDetailDialog(member),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.qr_code_2, size: 16),
                    label: const Text('会员码'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isDarkCard ? const Color(0xFFFBBF24) : (appDark ? AppColors.primaryLight : style.badgeColor),
                      side: BorderSide(color: isDarkCard ? const Color(0xFFF59E0B) : style.borderColor),
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    ),
                    onPressed: () => _showMemberQrCodeDialog(member),
                  ),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.add_card, size: 16),
                    label: const Text('储值充值'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDarkCard ? const Color(0xFFF59E0B) : AppColors.primary,
                      foregroundColor: isDarkCard ? const Color(0xFF0F172A) : Colors.white,
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    ),
                    onPressed: () => _openRechargeDialog(member),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAssetItem(
    String label,
    String value, {
    bool isPrimary = false,
    Color? primaryColor,
    bool isDarkCard = false,
    required AppSurfaceTokens surface,
  }) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: isPrimary ? 16 : 15,
            fontWeight: FontWeight.w700,
            color: isPrimary ? (primaryColor ?? AppColors.primary) : (isDarkCard ? Colors.white : surface.textPrimary),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: 11, color: isDarkCard ? const Color(0xFF94A3B8) : surface.textSecondary)),
      ],
    );
  }
}
