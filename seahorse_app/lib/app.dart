import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'core/network/api_client.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'l10n/app_localizations.dart';
import 'providers/auth_provider.dart';
import 'providers/store_provider.dart';
import 'providers/space_provider.dart';
import 'providers/appointment_provider.dart';
import 'providers/cashier_provider.dart';
import 'providers/member_provider.dart';
import 'services/notification_poll_service.dart';
import 'views/login/login_view.dart';
import 'views/splash_view.dart';

class SeahorseApp extends StatefulWidget {
  const SeahorseApp({Key? key}) : super(key: key);

  @override
  State<SeahorseApp> createState() => _SeahorseAppState();
}

class _SeahorseAppState extends State<SeahorseApp> with WidgetsBindingObserver {
  final AuthProvider _authProvider = AuthProvider();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ApiClient.onUnauthorized = (message) {
      NotificationPollService().stopPolling();
      _authProvider.logout();
      final nav = ApiClient.navigatorKey.currentState;
      final ctx = ApiClient.navigatorKey.currentContext;
      if (ctx != null) {
        ScaffoldMessenger.maybeOf(ctx)?.hideCurrentSnackBar();
        ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
      if (nav != null) {
        nav.pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginView()),
          (route) => false,
        );
      }
    };
  }

  @override
  void didChangePlatformBrightness() {
    ThemeController.instance.syncSystemOverlay(
      WidgetsBinding.instance.platformDispatcher.platformBrightness,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ApiClient.onUnauthorized = null;
    _authProvider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _authProvider),
        ChangeNotifierProvider(create: (_) => StoreProvider()),
        ChangeNotifierProvider(create: (_) => SpaceProvider()),
        ChangeNotifierProvider(create: (_) => AppointmentProvider()),
        ChangeNotifierProvider(create: (_) => CashierProvider()),
        ChangeNotifierProvider(create: (_) => MemberProvider()),
      ],
      child: AnimatedBuilder(
        animation: Listenable.merge([
          LocaleController.instance,
          ThemeController.instance,
        ]),
        builder: (context, _) {
          final l10n = LocaleController.instance;
          final themeCtrl = ThemeController.instance;
          themeCtrl.syncSystemOverlay(
            WidgetsBinding.instance.platformDispatcher.platformBrightness,
          );
          return MaterialApp(
            navigatorKey: ApiClient.navigatorKey,
            title: l10n.t('appName'),
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeCtrl.themeMode,
            locale: l10n.flutterLocale,
            supportedLocales: LocaleController.flutterLocales,
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) {
              return Directionality(
                textDirection: l10n.textDirection,
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: const SplashView(),
          );
        },
      ),
    );
  }
}
