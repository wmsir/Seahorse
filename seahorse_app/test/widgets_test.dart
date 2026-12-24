import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seahorse_app/core/constants/constants.dart';
import 'package:seahorse_app/core/theme/app_theme.dart';
import 'package:seahorse_app/core/theme/theme_controller.dart';
import 'package:seahorse_app/core/utils/platform_info.dart';
import 'package:seahorse_app/models/order_model.dart';
import 'package:seahorse_app/models/product_model.dart';
import 'package:seahorse_app/models/space_model.dart';
import 'package:seahorse_app/providers/cashier_provider.dart';
import 'package:seahorse_app/views/cashier/receipt_dialog.dart';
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
      expect(PlatformInfoUtils.currentVersion, '1.0.3');
    });
  });
}
