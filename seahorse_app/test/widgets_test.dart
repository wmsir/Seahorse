import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:seahorse_app/core/constants/constants.dart';
import 'package:seahorse_app/core/network/api_client.dart';
import 'package:seahorse_app/core/theme/app_theme.dart';
import 'package:seahorse_app/core/theme/theme_controller.dart';
import 'package:seahorse_app/core/utils/platform_info.dart';
import 'package:seahorse_app/models/member_model.dart';
import 'package:seahorse_app/models/order_model.dart';
import 'package:seahorse_app/models/product_model.dart';
import 'package:seahorse_app/models/space_model.dart';
import 'package:seahorse_app/providers/cashier_provider.dart';
import 'package:seahorse_app/providers/member_provider.dart';
import 'package:seahorse_app/providers/space_provider.dart';
import 'package:seahorse_app/providers/store_provider.dart';
import 'package:seahorse_app/views/cashier/checkout_dialog.dart';
import 'package:seahorse_app/views/cashier/receipt_dialog.dart';
import 'package:seahorse_app/views/members/member_create_dialog.dart';
import 'package:seahorse_app/views/members/member_recharge_dialog.dart';
import 'package:seahorse_app/widgets/app_skeleton.dart';
import 'package:seahorse_app/widgets/metric_card.dart';
import 'package:seahorse_app/widgets/room_card.dart';
import 'package:seahorse_app/widgets/status_badge.dart';

void main() {
  group('UI Widgets & Experience Tests', () {
    testWidgets('1. MetricCard renders title, value, subtitle and icon', (WidgetTester tester) async {
      bool tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: MetricCard(
              title: '今日营收',
              value: '¥ 12,860',
              subtitle: '+18.5% 较昨日',
              icon: Icons.attach_money,
              iconColor: Colors.amber,
              onTap: () {
                tapped = true;
              },
            ),
          ),
        ),
      );

      expect(find.text('今日营收'), findsOneWidget);
      expect(find.text('¥ 12,860'), findsOneWidget);
      expect(find.text('+18.5% 较昨日'), findsOneWidget);
      expect(find.byIcon(Icons.attach_money), findsOneWidget);

      await tester.tap(find.byType(MetricCard));
      expect(tapped, isTrue);
    });

    testWidgets('2. StatusBadge renders label, icon and applies colors', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: StatusBadge(
              label: '服务中',
              textColor: Colors.blue,
              backgroundColor: Color(0xFFDBEAFE),
              icon: Icons.play_circle_outline,
            ),
          ),
        ),
      );

      expect(find.text('服务中'), findsOneWidget);
      expect(find.byIcon(Icons.play_circle_outline), findsOneWidget);
    });

    testWidgets('3. RoomCard renders occupied & idle states cleanly in Dark Theme', (WidgetTester tester) async {
      bool quickActionFired = false;
      final idleSpace = SpaceModel(
        id: 101,
        storeId: 'S001',
        spaceCode: 'V01',
        spaceName: '海韵尊享包厢',
        floorZone: '二楼VIP区',
        capacity: 4,
        status: SpaceStatus.idle,
        minConsumeAmount: 198,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: RoomCard(
              space: idleSpace,
              onTap: () {},
              onQuickAction: () => quickActionFired = true,
            ),
          ),
        ),
      );

      expect(find.text('V01'), findsOneWidget);
      expect(find.text('海韵尊享包厢'), findsOneWidget);
      expect(find.text('立即开台'), findsOneWidget);

      await tester.tap(find.text('立即开台'));
      expect(quickActionFired, isTrue);
    });

    testWidgets('4. ReceiptDialog renders commercial customer label and copy button', (WidgetTester tester) async {
      final order = OrderModel(
        orderNo: 'SH20261224001',
        storeId: 'S001',
        spaceName: 'A01 尊享房',
        customerName: '陈女士',
        customerPhone: '13800138000',
        items: [
          OrderLineItem(id: 1, title: '招牌肩颈理疗', price: 168.0, quantity: 2),
        ],
        totalAmount: 336.0,
        discountAmount: 33.6,
        payableAmount: 302.4,
        paymentMethod: PaymentMethod.wechat,
        createTime: DateTime(2026, 12, 24, 15, 30),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: ReceiptDialog(order: order, storeName: '海马旗舰门店'),
          ),
        ),
      );

      expect(find.text('消费顾客'), findsOneWidget);
      expect(find.text('就诊顾客：'), findsNothing);
      expect(find.text('复制凭条'), findsOneWidget);
      expect(find.text('完成并返回'), findsOneWidget);
    });

    testWidgets('5. AppSkeletonCard honors disableAnimations accessibility setting', (WidgetTester tester) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              body: AppSkeletonCard(height: 112),
            ),
          ),
        ),
      );

      expect(find.byType(AppSkeletonCard), findsOneWidget);
    });

    test('6. ThemeController switches theme modes and haptics preference', () async {
      final ctrl = ThemeController.instance;
      await ctrl.setThemeMode(ThemeMode.dark);
      expect(ctrl.themeMode, ThemeMode.dark);
      expect(ctrl.modeCode, 'dark');

      await ctrl.setHapticsEnabled(false);
      expect(ctrl.hapticsEnabled, isFalse);

      await ctrl.setThemeMode(ThemeMode.system);
      await ctrl.setHapticsEnabled(true);
      expect(ctrl.themeMode, ThemeMode.system);
      expect(ctrl.hapticsEnabled, isTrue);
    });

    test('7. CashierProvider tracks totalCartQuantity and per-product quantity accurately', () {
      final cashier = CashierProvider();
      final p1 = ProductModel(id: 1, productCode: 'P001', title: '矿泉水', category: '饮品', price: 5.0);
      final p2 = ProductModel(id: 2, productCode: 'P002', title: '肩颈SPA', category: '服务', price: 128.0);

      cashier.addToCart(p1);
      cashier.addToCart(p1);
      cashier.addToCart(p1);
      cashier.addToCart(p2);

      expect(cashier.cartItems.length, 2);
      expect(cashier.totalCartQuantity, 4);
      expect(cashier.quantityOfProduct(1), 3);
      expect(cashier.quantityOfProduct(2), 1);
      expect(cashier.quantityOfProduct(999), 0);
    });

    test('8. PlatformInfoUtils reports unified current version string', () {
      final full = PlatformInfoUtils.getFullVersionString();
      expect(full, contains('v${PlatformInfoUtils.currentVersion}'));
      expect(PlatformInfoUtils.currentVersion, '1.0.5');
    });

    testWidgets('9. CheckoutDialog renders cleanly in dark mode on 360dp phone with walk-in option',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final cashier = CashierProvider();
      cashier.addToCart(ProductModel(id: 10, productCode: 'SRV-10', title: '经络推拿', category: '养生', price: 198.0));

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<CashierProvider>.value(value: cashier),
            ChangeNotifierProvider<MemberProvider>(create: (_) => MemberProvider()),
            ChangeNotifierProvider<StoreProvider>(create: (_) => StoreProvider()),
            ChangeNotifierProvider<SpaceProvider>(create: (_) => SpaceProvider()),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(body: CheckoutDialog()),
          ),
        ),
      );

      expect(find.text('移动结账收银'), findsOneWidget);
      expect(find.text('散客结账 (不绑定会员)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('10. MemberRechargeDialog updates credit total when selecting preset in dark mode',
        (WidgetTester tester) async {
      final member = MemberModel(
        id: 1,
        memberNo: 'VIP001',
        name: '林清雅',
        phone: '13800138001',
        levelName: '黄金VIP',
        balance: 500.0,
        points: 1200,
        registerDate: '2026-01-01',
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<MemberProvider>(
          create: (_) => MemberProvider(),
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(body: MemberRechargeDialog(member: member)),
          ),
        ),
      );

      expect(find.textContaining('会员卡充值'), findsOneWidget);
      await tester.tap(find.text('充 2000 送 350'));
      await tester.pump();
      expect(find.textContaining('2,350'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('11. CashierProvider applies dual service/product member discount accurately', () {
      final cashier = CashierProvider();
      final goldMember = MemberModel.fromJson({
        'id': 8,
        'memberNo': 'HM880008',
        'name': '黄金会员',
        'phone': '13800000008',
        'level': 'GOLD',
        'balance': 500,
      });
      expect(goldMember.discountRate, 0.90);
      expect(goldMember.productDiscountRate, 0.95);

      cashier.addToCart(ProductModel(
        id: 1,
        productCode: 'SRV01',
        title: '肩颈SPA',
        category: '服务',
        price: 100.0,
        type: 'SERVICE',
      ));
      cashier.addToCart(ProductModel(
        id: 2,
        productCode: 'PRD01',
        title: '护发精油',
        category: '零售',
        price: 100.0,
        type: 'PHYSICAL',
      ));
      cashier.setDiscountRate(goldMember.discountRate, productRate: goldMember.productDiscountRate);

      expect(cashier.rawTotalAmount, 200.0);
      expect(cashier.payableAmount, 185.0);
      expect(cashier.discountAmount, 15.0);
    });

    test('12. ApiClient.isSuccess rejects HTTP 200 with business error code', () {
      final req = RequestOptions(path: '/test');
      final okResp = Response(requestOptions: req, statusCode: 200, data: {'code': 200, 'data': {}});
      final errResp = Response(requestOptions: req, statusCode: 200, data: {'code': 403, 'message': '权限不足'});

      expect(ApiClient.isSuccess(okResp), isTrue);
      expect(ApiClient.isSuccess(errResp), isFalse);
      expect(ApiClient.extractErrorMessage(errResp), '权限不足');
    });

    testWidgets('13. MemberCreateDialog renders cleanly in dark mode on 360dp phone',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<MemberProvider>(create: (_) => MemberProvider()),
            ChangeNotifierProvider<StoreProvider>(create: (_) => StoreProvider()),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(body: MemberCreateDialog()),
          ),
        ),
      );

      expect(find.text('新建会员建档'), findsOneWidget);
      expect(find.text('确认办理开卡'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
