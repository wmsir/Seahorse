import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'core/theme/app_theme.dart';
import 'l10n/app_localizations.dart';
import 'providers/auth_provider.dart';
import 'providers/store_provider.dart';
import 'providers/space_provider.dart';
import 'providers/appointment_provider.dart';
import 'providers/cashier_provider.dart';
import 'providers/member_provider.dart';
import 'views/splash_view.dart';

class SeahorseApp extends StatelessWidget {
  const SeahorseApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => StoreProvider()),
        ChangeNotifierProvider(create: (_) => SpaceProvider()),
        ChangeNotifierProvider(create: (_) => AppointmentProvider()),
        ChangeNotifierProvider(create: (_) => CashierProvider()),
        ChangeNotifierProvider(create: (_) => MemberProvider()),
      ],
      child: AnimatedBuilder(
        animation: LocaleController.instance,
        builder: (context, _) {
          final l10n = LocaleController.instance;
          return MaterialApp(
            title: l10n.t('appName'),
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: ThemeMode.system,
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
