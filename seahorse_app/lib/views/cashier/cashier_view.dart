import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_feedback.dart';
import '../../core/utils/formatters.dart';
import '../../models/product_model.dart';
import '../../providers/cashier_provider.dart';
import '../../providers/store_provider.dart';
import '../../widgets/app_skeleton.dart';
import '../../widgets/empty_state.dart';
import '../../models/member_model.dart';
import '../../providers/member_provider.dart';
import '../scanner/camera_scanner_view.dart';
import 'checkout_dialog.dart';

class CashierView extends StatefulWidget {
  const CashierView({Key? key}) : super(key: key);

  @override
  State<CashierView> createState() => _CashierViewState();
}

class _CashierViewState extends State<CashierView> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'ALL';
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
          final s = context.read<StoreProvider>();
          context.read<CashierProvider>().loadProducts(storeId: s.currentStoreId);
          context.read<CashierProvider>().loadCategories(
            industry: s.currentStore?.industry.code,
            storeId: s.currentStoreId,
            tenantId: s.currentStore?.tenantId,
          );
        }
      });
    }
  }

  List<String> get _categories {
    final cashier = context.read<CashierProvider>();
    final set = <String>{'ALL'};
    for (var p in cashier.products) {
      set.add(p.category);
    }
    return set.toList();
  }

  void _showCartSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => const _CartBottomSheet(),
    );
  }

  void _scanBarcodeToAdd() async {
    final cashier = context.read<CashierProvider>();
    final res = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const CameraScannerView(
          purpose: ScanPurpose.cashierAdd,
          title: '结账扫码 / 扫码点单加车',
        ),
      ),
    );
    if (res != null && res['success'] == true && mounted) {
      final code = (res['code'] ?? res['barcode'] ?? '').toString().trim();
      if (code.isEmpty) return;

      // 关键判定：如果用户选择了【会员码】模式，或扫出的是会员专属格式，绝不能弹“新商品录入”
      final isMember = res['isMemberCode'] == true ||
          res['purpose'] == ScanPurpose.memberLookup ||
          res['scanType'] == '顾客专属会员码' ||
          code.startsWith('SEAHORSE:MEMBER:') ||
          RegExp(r'^(M|VIP|CARD)\d+', caseSensitive: false).hasMatch(code);

      if (isMember) {
        _handleMemberCodeInCashier(code);
        return;
      }

      final matched = cashier.findProductByBarcode(code);
      if (matched != null) {
        // 匹配到已录入商品：直接显示价格并加入待结算清单
        cashier.addToCart(matched);
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF065F46),
            duration: const Duration(seconds: 3),
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.greenAccent, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('📷 扫码成功：【${matched.title}】', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      Text('单价: ¥${matched.price.toStringAsFixed(2)} | 条码: ${matched.productCode}，已计入待结算清单！', style: const TextStyle(fontSize: 11, color: Colors.white70)),
                    ],
                  ),
                ),
              ],
            ),
            action: SnackBarAction(
              label: '查看清单',
              textColor: Colors.amberAccent,
              onPressed: _showCartSheet,
            ),
          ),
        );
      } else if (RegExp(r'^1[3-9]\d{9}$').hasMatch(code)) {
        // 扫到11位手机号：优先作为会员识别绑定
        _handleMemberCodeInCashier(code);
      } else {
        // 未录入商品：弹出快捷录入登记弹窗，录入后自动加入待结算清单
        _showQuickRegisterAndAddToCartDialog(code);
      }
    }
  }

  void _handleMemberCodeInCashier(String rawCode) {
    final cashier = context.read<CashierProvider>();
    final memberProv = context.read<MemberProvider>();
    String cleanCode = rawCode;
    if (cleanCode.startsWith('SEAHORSE:MEMBER:')) {
      cleanCode = cleanCode.replaceFirst('SEAHORSE:MEMBER:', '');
    }

    final members = memberProv.members;
    MemberModel? matchedMember;
    try {
      matchedMember = members.firstWhere(
        (m) => m.phone == cleanCode ||
               m.memberNo == cleanCode ||
               m.cardNo == cleanCode ||
               m.timesCards.any((c) => c.cardNo == cleanCode) ||
               m.id.toString() == cleanCode,
      );
    } catch (_) {
      matchedMember = null;
    }

    if (matchedMember != null) {
      cashier.setCustomer(
        matchedMember.name,
        matchedMember.phone,
        discountRate: matchedMember.discountRate,
      );
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF0F766E),
          duration: const Duration(seconds: 4),
          content: Row(
            children: [
              const Icon(Icons.verified, color: Colors.greenAccent, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('👤 会员扫码识别成功：【${matchedMember.name}】',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white)),
                    Text(
                      '手机: ${matchedMember.phone} | 等级: ${matchedMember.levelName} (${(matchedMember.discountRate * 10).toStringAsFixed(1)}折) | 储值余额: ¥${matchedMember.balance.toStringAsFixed(2)}',
                      style: const TextStyle(fontSize: 11, color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      // 虽未在本地列表中精确命中，但已按会员凭证关联收银台，杜绝误弹商品录入
      cashier.setCustomer('会员顾客', cleanCode);
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFD97706),
          duration: const Duration(seconds: 4),
          content: Row(
            children: [
              const Icon(Icons.badge_outlined, color: Colors.amberAccent, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('👤 识别到会员标识码: $cleanCode',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white)),
                    const Text('已成功关联为当前结账顾客。若为首次到店新客，点击结账即可开卡充值。',
                        style: TextStyle(fontSize: 11, color: Colors.white70)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  void _showQuickRegisterAndAddToCartDialog(String barcode) {
    final cashier = context.read<CashierProvider>();
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    final stockCtrl = TextEditingController(text: '50');
    String category = '酒水饮料';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(8)),
                  child: const Icon(Icons.add_shopping_cart, color: Color(0xFFD97706), size: 22),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text('新商品扫码快捷录入', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.qr_code, size: 16, color: AppColors.primary),
                        const SizedBox(width: 6),
                        const Text('扫描条形码: ', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        Text(barcode, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primary, fontFamily: 'monospace')),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('系统中暂未收录该条形码，请输入品名及价格，保存后将自动加入当前待结算清单：', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                  const SizedBox(height: 12),

                  TextField(
                    controller: nameCtrl,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: '商品品名 *',
                      hintText: '如 怡宝纯净水 555ml',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),

                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: priceCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: '零售单价 (¥) *',
                            hintText: '如 3.0',
                            prefixText: '¥ ',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: costCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: '进货成本 (¥)',
                            hintText: '如 1.2',
                            prefixText: '¥ ',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: category,
                          decoration: const InputDecoration(
                            labelText: '所属品类',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(value: '酒水饮料', child: Text('酒水饮料')),
                            DropdownMenuItem(value: '休闲零食', child: Text('休闲零食')),
                            DropdownMenuItem(value: 'SPA精油', child: Text('SPA精油')),
                            DropdownMenuItem(value: '个护耗材', child: Text('个护耗材')),
                            DropdownMenuItem(value: '增值增项', child: Text('增值增项')),
                          ],
                          onChanged: (val) {
                            if (val != null) setDlgState(() => category = val);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: stockCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: '入库库存',
                            hintText: '50',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('取消'),
              ),
              ElevatedButton.icon(
                icon: const Icon(Icons.check, size: 18, color: Colors.white),
                label: const Text('录入并计入结算单', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                onPressed: () async {
                  final name = nameCtrl.text.trim();
                  final price = double.tryParse(priceCtrl.text.trim()) ?? 0.0;
                  final cost = double.tryParse(costCtrl.text.trim()) ?? 0.0;
                  final stock = int.tryParse(stockCtrl.text.trim()) ?? 50;

                  if (name.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请填写商品品名！')));
                    return;
                  }
                  if (price <= 0) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请填写有效的销售单价！')));
                    return;
                  }

                  Navigator.pop(ctx);

                  final newProd = ProductModel(
                    id: 0,
                    productCode: barcode,
                    title: name,
                    category: category,
                    price: price,
                    cost: cost,
                    type: 'PHYSICAL',
                    stock: stock,
                    unit: '件',
                    description: '扫码收银快捷建档录入',
                  );

                  // 持久化保存至服务端
                  final saved = await cashier.saveProductToServer(newProd);
                  final itemToAdd = saved ?? newProd;

                  // 自动加车计入待结算清单
                  cashier.addToCart(itemToAdd);

                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: AppColors.success,
                        content: Text('🎉 已录入【$name】(单价 ¥${price.toStringAsFixed(2)}) 并已加入待结算清单！'),
                        action: SnackBarAction(
                          label: '去结账',
                          textColor: Colors.amberAccent,
                          onPressed: _showCartSheet,
                        ),
                      ),
                    );
                  }
                },
              ),
            ],
          );
        },
      ),
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        nameCtrl.dispose();
        priceCtrl.dispose();
        costCtrl.dispose();
        stockCtrl.dispose();
      });
    });
  }

  void _scanBarcodeToStockIn() async {
    final res = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CameraScannerView(purpose: ScanPurpose.inventory)),
    );
    if (res != null && res['success'] == true && mounted) {
      final code = res['code'].toString().trim();
      _showQuickRegisterAndAddToCartDialog(code);
    }
  }

  Future<void> _refreshProducts() async {
    final cashier = context.read<CashierProvider>();
    final ok = await cashier.loadProducts();
    if (mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(ok ? Icons.check_circle : Icons.error_outline, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Text(ok ? '🔄 已刷新获取最新商品及价格列表' : '⚠️ 刷新失败，请检查网络连接'),
            ],
          ),
          backgroundColor: ok ? const Color(0xFF059669) : AppColors.error,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _showEditProductDialog(ProductModel product) {
    final cashier = context.read<CashierProvider>();
    final nameCtrl = TextEditingController(text: product.title);
    final priceCtrl = TextEditingController(text: product.price.toStringAsFixed(2));
    final costCtrl = TextEditingController(text: product.cost.toStringAsFixed(2));
    final stockCtrl = TextEditingController(text: product.stock.toString());
    final unitCtrl = TextEditingController(text: product.unit);
    final durationCtrl = TextEditingController(text: product.durationMinutes.toString());
    final descCtrl = TextEditingController(text: product.description);
    final codeCtrl = TextEditingController(text: product.productCode);

    final availableCats = _categories.where((c) => c != 'ALL').toList();
    if (availableCats.isEmpty) {
      availableCats.addAll(['特色服务', '日常洗护', '护理套餐', '酒水饮料', '个护耗材']);
    }
    String editCategory = product.category.isNotEmpty && availableCats.contains(product.category)
        ? product.category
        : (availableCats.isNotEmpty ? availableCats.first : '特色服务');
    String editProductType = product.type.isNotEmpty ? product.type : 'PHYSICAL';
    String? inSheetError;
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalContext, setSheetState) {
            final isService = editProductType == 'SERVICE';
            final isPhysical = editProductType == 'PHYSICAL';

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(modalContext).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.edit_note, color: AppColors.primary, size: 22),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('修改商品信息', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                                Text('ID: ${product.id > 0 ? product.id : "本地"} · 编码: ${product.productCode}',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                              ],
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    if (inSheetError != null) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFFECACA)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline, size: 16, color: AppColors.error),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                inSheetError!,
                                style: const TextStyle(fontSize: 12, color: Color(0xFF991B1B), fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    TextField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: '商品 / 服务品名 *',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onChanged: (_) {
                        if (inSheetError != null) setSheetState(() => inSheetError = null);
                      },
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: const {'PHYSICAL', 'SERVICE', 'PACKAGE', 'MATERIAL'}.contains(editProductType)
                                ? editProductType
                                : 'PHYSICAL',
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: '属性类型',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            items: const [
                              DropdownMenuItem(value: 'PHYSICAL', child: Text('🧴 实物零售品', overflow: TextOverflow.ellipsis)),
                              DropdownMenuItem(value: 'SERVICE', child: Text('💆 计量服务项', overflow: TextOverflow.ellipsis)),
                              DropdownMenuItem(value: 'PACKAGE', child: Text('🎁 组合套餐项', overflow: TextOverflow.ellipsis)),
                              DropdownMenuItem(value: 'MATERIAL', child: Text('🧪 耗材原料项', overflow: TextOverflow.ellipsis)),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setSheetState(() {
                                  editProductType = val;
                                  if (val == 'SERVICE') {
                                    unitCtrl.text = '次';
                                  } else if (val == 'PACKAGE') {
                                    unitCtrl.text = '套';
                                  } else if (val == 'PHYSICAL' || val == 'MATERIAL') {
                                    unitCtrl.text = '件';
                                  }
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Builder(
                            builder: (_) {
                              final dedupCats = <String>{...availableCats, if (editCategory.isNotEmpty) editCategory}.toList();
                              final safeCat = dedupCats.contains(editCategory)
                                  ? editCategory
                                  : (dedupCats.isNotEmpty ? dedupCats.first : '通用商品');
                              return DropdownButtonFormField<String>(
                                value: safeCat,
                                isExpanded: true,
                                decoration: InputDecoration(
                                  labelText: '所属品类',
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                items: dedupCats
                                    .map((c) => DropdownMenuItem(value: c, child: Text(c, overflow: TextOverflow.ellipsis)))
                                    .toList(),
                                onChanged: (val) {
                                  if (val != null) setSheetState(() => editCategory = val);
                                },
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: priceCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: InputDecoration(
                              labelText: '销售单价 (¥) *',
                              prefixText: '¥ ',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onChanged: (_) {
                              if (inSheetError != null) setSheetState(() => inSheetError = null);
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: costCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: InputDecoration(
                              labelText: '进价成本 (¥)',
                              prefixText: '¥ ',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        if (isPhysical) ...[
                          Expanded(
                            child: TextField(
                              controller: stockCtrl,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: '物理库存',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        if (isService) ...[
                          Expanded(
                            child: TextField(
                              controller: durationCtrl,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: '服务时长 (分钟)',
                                suffixText: '分钟',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: TextField(
                            controller: unitCtrl,
                            decoration: InputDecoration(
                              labelText: '计量单位',
                              hintText: isService ? '次' : '件',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: codeCtrl,
                      decoration: InputDecoration(
                        labelText: '商品条码 / 编号',
                        prefixIcon: const Icon(Icons.qr_code, size: 20),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: descCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: '规格描述 / 介绍说明 (选填)',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    const SizedBox(height: 20),

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        icon: isSaving
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                            : const Icon(Icons.save_outlined, color: Colors.white),
                        label: Text(
                          isSaving ? '正在同步保存云端...' : '确认保存修改 (同步至云端)',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: isSaving ? null : () async {
                          final name = nameCtrl.text.trim();
                          final cleanPrice = priceCtrl.text.replaceAll(RegExp(r'[^\d.]'), '');
                          final price = double.tryParse(cleanPrice) ?? product.price;
                          final cleanCost = costCtrl.text.replaceAll(RegExp(r'[^\d.]'), '');
                          final cost = double.tryParse(cleanCost) ?? product.cost;
                          final stock = int.tryParse(stockCtrl.text.trim()) ?? product.stock;
                          final duration = int.tryParse(durationCtrl.text.trim()) ?? product.durationMinutes;

                          if (name.isEmpty) {
                            setSheetState(() => inSheetError = '⚠️ 请填写商品品名！');
                            return;
                          }
                          if (price <= 0) {
                            setSheetState(() => inSheetError = '⚠️ 销售单价需大于 0！');
                            return;
                          }

                          setSheetState(() {
                            inSheetError = null;
                            isSaving = true;
                          });

                          final updated = ProductModel(
                            id: product.id,
                            productCode: codeCtrl.text.trim().isNotEmpty ? codeCtrl.text.trim() : product.productCode,
                            title: name,
                            category: editCategory,
                            price: price,
                            cost: cost,
                            type: editProductType,
                            stock: stock,
                            durationMinutes: duration,
                            unit: unitCtrl.text.trim().isEmpty ? product.unit : unitCtrl.text.trim(),
                            description: descCtrl.text.trim(),
                          );

                          Navigator.pop(ctx);

                          cashier.addProduct(updated);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('✅ 已成功更新【${updated.title}】并已同步！'),
                                backgroundColor: AppColors.success,
                              ),
                            );
                          }

                          await cashier.saveProductToServer(updated);
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.delete_outline, color: AppColors.error, size: 18),
                        label: const Text('删除此商品 (不可恢复)', style: TextStyle(color: AppColors.error, fontWeight: FontWeight.bold)),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Color(0xFFFCA5A5)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _confirmDeleteProduct(product);
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        nameCtrl.dispose();
        priceCtrl.dispose();
        costCtrl.dispose();
        stockCtrl.dispose();
        unitCtrl.dispose();
        durationCtrl.dispose();
        descCtrl.dispose();
        codeCtrl.dispose();
      });
    });
  }

  void _confirmDeleteProduct(ProductModel product) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: const [
            Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 24),
            SizedBox(width: 8),
            Text('确认删除商品？', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('即将从门店与云端下架并删除以下商品：', style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(product.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 4),
                  Text('编码: ${product.productCode.isNotEmpty ? product.productCode : "无"} · 标价: ¥${product.price.toStringAsFixed(2)}',
                      style: const TextStyle(fontSize: 12, color: Colors.black54)),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const Text('注：删除后该商品将从收银台和列表移除，无法再进行点单与计费。', style: TextStyle(fontSize: 11, color: AppColors.error)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final cashier = context.read<CashierProvider>();
      final success = await cashier.deleteProductFromServer(product.id, productCode: product.productCode);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(success ? '商品【${product.title}】已从云端彻底删除' : '商品【${product.title}】已从收银台移除'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    }
  }

  Future<void> _confirmClearCart(CashierProvider cashier) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空当前结算清单？', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Text('当前清单已添加 ${cashier.totalCartQuantity} 件商品/服务（合计 ${Formatters.currency(cashier.payableAmount)}），清空后需重新点选。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确认清空'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      cashier.clearCart();
      AppFeedback.showToast(context, '已清空待结算清单', icon: Icons.delete_sweep_outlined);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cashier = context.watch<CashierProvider>();
    final surface = context.appSurface;
    final isDark = context.isDarkTheme;
    final accentPrimary = isDark ? AppColors.primaryLight : AppColors.primary;
    final query = _searchQuery.trim().toLowerCase();

    final filteredProducts = cashier.products.where((p) {
      if (_selectedCategory != 'ALL' && p.category != _selectedCategory) {
        return false;
      }
      if (query.isNotEmpty) {
        final matchTitle = p.title.toLowerCase().contains(query);
        final matchCode = p.productCode.toLowerCase().contains(query);
        final matchDesc = p.description.toLowerCase().contains(query);
        final matchCat = p.category.toLowerCase().contains(query);
        if (!matchTitle && !matchCode && !matchDesc && !matchCat) {
          return false;
        }
      }
      return true;
    }).toList();

    final bool hasBoundContext =
        (cashier.customerName != null && cashier.customerName!.isNotEmpty) ||
        (cashier.selectedSpaceName != null && cashier.selectedSpaceName!.isNotEmpty);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('移动点单与收银台'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: '刷新商品与价格',
              onPressed: _refreshProducts,
            ),
            IconButton(
              icon: const Icon(Icons.qr_code_scanner_rounded),
              tooltip: '扫码枪点单 / 扫会员码',
              onPressed: _scanBarcodeToAdd,
            ),
            IconButton(
              icon: const Icon(Icons.inventory_2_outlined),
              tooltip: '商品扫码入库',
              onPressed: _scanBarcodeToStockIn,
            ),
            if (cashier.cartItems.isNotEmpty)
              TextButton(
                onPressed: () => _confirmClearCart(cashier),
                child: const Text('清空', style: TextStyle(color: AppColors.error)),
              ),
          ],
        ),
        body: Column(
          children: [
            // 搜索框 + 分类横向滑动条 + 已绑会员/房台状态条
            Container(
              color: surface.surface,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _searchCtrl,
                    decoration: InputDecoration(
                      hintText: '搜索商品名称、条码编号或服务项目...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_searchQuery.isNotEmpty)
                            IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 18),
                              tooltip: '清空搜索',
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _searchQuery = '');
                              },
                            ),
                          IconButton(
                            icon: Icon(Icons.qr_code_scanner_rounded, size: 20, color: accentPrimary),
                            tooltip: '扫码加购或扫会员码',
                            onPressed: _scanBarcodeToAdd,
                          ),
                        ],
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
                    ),
                    onChanged: (val) => setState(() => _searchQuery = val),
                  ),
                  if (hasBoundContext) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(isDark ? 0.18 : 0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.primary.withOpacity(0.28)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.verified_user_outlined, size: 16, color: accentPrimary),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              [
                                if (cashier.selectedSpaceName != null && cashier.selectedSpaceName!.isNotEmpty)
                                  '工位: ${cashier.selectedSpaceName}',
                                if (cashier.customerName != null && cashier.customerName!.isNotEmpty)
                                  '顾客: ${cashier.customerName}${cashier.discountRate < 0.999 ? ' (${(cashier.discountRate * 10).toStringAsFixed(1)}折)' : ''}',
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: accentPrimary),
                            ),
                          ),
                          if (cashier.customerName != null && cashier.customerName!.isNotEmpty)
                            InkWell(
                              onTap: () {
                                AppFeedback.selection();
                                cashier.setCustomer(null, null, discountRate: 1.0);
                              },
                              borderRadius: BorderRadius.circular(6),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                child: Text('解绑顾客', style: TextStyle(fontSize: 11, color: surface.textMuted)),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _categories.map((cat) {
                        final isSelected = _selectedCategory == cat;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8.0),
                          child: ChoiceChip(
                            label: Text(cat == 'ALL' ? '全部品类' : cat),
                            selected: isSelected,
                            onSelected: (_) {
                              AppFeedback.selection();
                              setState(() => _selectedCategory = cat);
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
                ],
              ),
            ),

            Divider(height: 1, color: surface.border),

            // 项目与商品卡片列表 (支持下拉手势刷新与骨架屏)
            Expanded(
              child: cashier.isLoading && cashier.products.isEmpty
                  ? ListView.separated(
                      padding: const EdgeInsets.all(14),
                      itemCount: 5,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, __) => const AppSkeletonCard(height: 88),
                    )
                  : RefreshIndicator(
                      onRefresh: _refreshProducts,
                      color: AppColors.primary,
                      child: filteredProducts.isEmpty
                          ? SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 20),
                                alignment: Alignment.center,
                                child: EmptyState(
                                  title: query.isNotEmpty
                                      ? '未找到匹配「$_searchQuery」的商品'
                                      : (_selectedCategory == 'ALL' ? '暂无在售商品或服务项目' : '当前分类暂无商品'),
                                  subtitle: query.isNotEmpty
                                      ? '可尝试清空搜索词或直接点击右上角扫码加购'
                                      : '可在门店管理中录入商品，或点击右上角扫码入库（下拉可刷新）',
                                  icon: Icons.shopping_bag_outlined,
                                  actionLabel: (query.isNotEmpty || _selectedCategory != 'ALL') ? '查看全部商品' : null,
                                  onAction: (query.isNotEmpty || _selectedCategory != 'ALL')
                                      ? () {
                                          _searchCtrl.clear();
                                          setState(() {
                                            _searchQuery = '';
                                            _selectedCategory = 'ALL';
                                          });
                                        }
                                      : null,
                                ),
                              ),
                            )
                          : ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(14, 12, 14, 100),
                              itemCount: filteredProducts.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 10),
                              itemBuilder: (ctx, idx) {
                                final product = filteredProducts[idx];
                                return _buildProductCard(product, cashier);
                              },
                            ),
                    ),
            ),
          ],
        ),

        // 底部结算浮条
        bottomSheet: cashier.cartItems.isEmpty
            ? null
            : Container(
                decoration: BoxDecoration(
                  color: surface.surface,
                  border: Border(top: BorderSide(color: surface.border)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(isDark ? 0.32 : 0.08),
                      blurRadius: 14,
                      offset: const Offset(0, -3),
                    ),
                  ],
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                child: SafeArea(
                  top: false,
                  child: Row(
                    children: [
                      InkWell(
                        onTap: () {
                          AppFeedback.selection();
                          _showCartSheet();
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(11),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withOpacity(isDark ? 0.22 : 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(Icons.shopping_cart_rounded, color: accentPrimary),
                            ),
                            Positioned(
                              top: -5,
                              right: -5,
                              child: Container(
                                constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: AppColors.error,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${cashier.totalCartQuantity}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: InkWell(
                          onTap: _showCartSheet,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text('应付 ', style: TextStyle(fontSize: 12.5, color: surface.textSecondary)),
                                  Text(
                                    Formatters.currency(cashier.payableAmount),
                                    style: TextStyle(
                                      fontSize: 18.5,
                                      fontWeight: FontWeight.w700,
                                      color: accentPrimary,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                    ),
                                  ),
                                  if (cashier.discountAmount > 0) ...[
                                    const SizedBox(width: 6),
                                    Text(
                                      Formatters.currency(cashier.rawTotalAmount),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: surface.textMuted,
                                        decoration: TextDecoration.lineThrough,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              if (cashier.selectedSpaceName != null)
                                Text(
                                  '已关联：${cashier.selectedSpaceName}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11, color: isDark ? const Color(0xFF38BDF8) : AppColors.info),
                                )
                              else
                                Text(
                                  '共 ${cashier.totalCartQuantity} 件 · 点击查看明细',
                                  style: TextStyle(fontSize: 11, color: surface.textMuted),
                                ),
                            ],
                          ),
                        ),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                          backgroundColor: AppColors.primary,
                        ),
                        onPressed: () {
                          AppFeedback.lightTap();
                          showDialog(
                            context: context,
                            builder: (_) => const CheckoutDialog(),
                          );
                        },
                        child: const Text('立即结算', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildProductCard(ProductModel product, CashierProvider cashier) {
    final surface = context.appSurface;
    final isDark = context.isDarkTheme;
    final accentPrimary = isDark ? AppColors.primaryLight : AppColors.primary;
    final int qtyInCart = cashier.quantityOfProduct(product.id);
    final bool isOutOfStock = product.isPhysical && product.stock <= 0;

    return Material(
      color: surface.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: qtyInCart > 0 ? accentPrimary.withOpacity(0.55) : surface.border,
          width: qtyInCart > 0 ? 1.3 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: product.type == 'SERVICE'
                    ? AppColors.primary.withOpacity(isDark ? 0.2 : 0.11)
                    : AppColors.accent.withOpacity(isDark ? 0.2 : 0.11),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                product.type == 'SERVICE' ? Icons.spa_outlined : Icons.inventory_2_outlined,
                color: product.type == 'SERVICE' ? accentPrimary : AppColors.accent,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: surface.textPrimary),
                  ),
                  if (product.description.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      product.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: surface.textMuted),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        Formatters.currency(product.price),
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: accentPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (product.durationMinutes > 0)
                        Text(
                          '${product.durationMinutes}分钟',
                          style: TextStyle(fontSize: 11.5, color: surface.textSecondary),
                        ),
                      if (product.isPhysical)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: isOutOfStock
                                ? AppColors.error.withOpacity(0.16)
                                : (product.stock <= 5
                                    ? AppColors.warning.withOpacity(0.16)
                                    : surface.surfaceMuted),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isOutOfStock ? '库存不足' : '库存 ${product.stock} ${product.unit}',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: isOutOfStock
                                  ? AppColors.error
                                  : (product.stock <= 5 ? AppColors.gold : surface.textSecondary),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (qtyInCart > 0)
                  Container(
                    decoration: BoxDecoration(
                      color: surface.surfaceMuted,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: accentPrimary.withOpacity(0.35)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          onTap: () {
                            AppFeedback.selection();
                            cashier.updateQuantity(product.id, qtyInCart - 1);
                          },
                          borderRadius: BorderRadius.circular(999),
                          child: Padding(
                            padding: const EdgeInsets.all(7),
                            child: Icon(Icons.remove_rounded, size: 17, color: surface.textPrimary),
                          ),
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: 22),
                          child: Text(
                            '$qtyInCart',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: accentPrimary,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () {
                            AppFeedback.selection();
                            cashier.addToCart(product);
                          },
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            padding: const EdgeInsets.all(7),
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.add_rounded, size: 17, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  IconButton.filled(
                    icon: const Icon(Icons.add_rounded, size: 20),
                    tooltip: '加入结算清单',
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(38, 38),
                    ),
                    onPressed: () {
                      AppFeedback.selection();
                      cashier.addToCart(product);
                    },
                  ),
                PopupMenuButton<String>(
                  icon: Icon(Icons.more_vert_rounded, size: 20, color: surface.textMuted),
                  tooltip: '商品管理操作',
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  onSelected: (action) {
                    if (action == 'edit') {
                      _showEditProductDialog(product);
                    } else if (action == 'delete') {
                      _confirmDeleteProduct(product);
                    }
                  },
                  itemBuilder: (ctx) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit_note, size: 18, color: AppColors.primary),
                          SizedBox(width: 8),
                          Text('修改商品信息', style: TextStyle(fontSize: 13)),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline, size: 18, color: AppColors.error),
                          SizedBox(width: 8),
                          Text('删除商品 (下架)', style: TextStyle(fontSize: 13, color: AppColors.error)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CartBottomSheet extends StatelessWidget {
  const _CartBottomSheet({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final cashier = context.watch<CashierProvider>();
    final surface = context.appSurface;
    final isDark = context.isDarkTheme;
    final accentPrimary = isDark ? AppColors.primaryLight : AppColors.primary;
    final int totalCount = cashier.totalCartQuantity;

    return Container(
      decoration: BoxDecoration(
        color: surface.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.of(context).padding.bottom + 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: surface.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.shopping_cart_outlined, color: accentPrimary, size: 20),
                  const SizedBox(width: 8),
                  Text('待结算消费清单', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: surface.textPrimary)),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(isDark ? 0.22 : 0.1),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '共 $totalCount 件',
                      style: TextStyle(fontSize: 11, color: accentPrimary, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              if (cashier.cartItems.isNotEmpty)
                TextButton(
                  onPressed: () {
                    AppFeedback.selection();
                    cashier.clearCart();
                    Navigator.pop(context);
                  },
                  child: const Text('清空清单', style: TextStyle(color: AppColors.error, fontSize: 13)),
                ),
            ],
          ),
          const Divider(height: 16),
          if (cashier.cartItems.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 30),
              child: Center(
                child: Text('待结算清单为空，请使用上方扫码或点击商品加购', style: TextStyle(color: surface.textMuted, fontSize: 13)),
              ),
            )
          else ...[
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.45),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: cashier.cartItems.length,
                separatorBuilder: (_, __) => const Divider(height: 12),
                itemBuilder: (context, idx) {
                  final item = cashier.cartItems[idx];
                  return Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item.title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: surface.textPrimary)),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Text(Formatters.currency(item.price), style: TextStyle(color: accentPrimary, fontSize: 12)),
                                const SizedBox(width: 8),
                                Text(
                                  '小计 ${Formatters.currency(item.subtotal)}',
                                  style: TextStyle(
                                    color: isDark ? AppColors.goldLight : AppColors.gold,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.remove_circle_outline, size: 22, color: surface.textMuted),
                        onPressed: () {
                          AppFeedback.selection();
                          cashier.updateQuantity(item.id, item.quantity - 1);
                        },
                      ),
                      Text(
                        '${item.quantity}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: surface.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.add_circle, size: 22, color: accentPrimary),
                        onPressed: () {
                          AppFeedback.selection();
                          cashier.updateQuantity(item.id, item.quantity + 1);
                        },
                      ),
                    ],
                  );
                },
              ),
            ),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cashier.discountAmount > 0 ? '折后应付总额' : '待付应结总额',
                      style: TextStyle(fontSize: 12, color: surface.textSecondary),
                    ),
                    Text(
                      Formatters.currency(cashier.payableAmount),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: isDark ? AppColors.goldLight : AppColors.gold,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                ElevatedButton.icon(
                  icon: const Icon(Icons.check_circle_outline, size: 18, color: Colors.white),
                  label: const Text('立即结账收银', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () {
                    AppFeedback.lightTap();
                    Navigator.pop(context);
                    showDialog(
                      context: context,
                      builder: (_) => const CheckoutDialog(),
                    );
                  },
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
