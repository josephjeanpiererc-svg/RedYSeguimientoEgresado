import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import 'screens/splash_screen.dart';
import 'services/auth_service.dart';
import 'services/app_settings.dart';
import 'services/messaging_service.dart';
import 'services/registry_service.dart';
import 'theme/app_colors.dart';

class MyApp extends StatefulWidget {
  const MyApp({
    super.key,
    this.authService,
    this.appSettings,
    this.registryService,
    this.messagingService,
  });

  final AuthGateway? authService;
  final AppSettings? appSettings;
  final RegistryGateway? registryService;
  final MessagingGateway? messagingService;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  late final AppSettings _settings = widget.appSettings ?? AppSettings();
  late final AuthGateway _authService = widget.authService ?? AuthService();
  final _navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!kIsWeb && state == AppLifecycleState.detached) {
      unawaited(_authService.signOut());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _settings,
      builder: (context, _) {
        return MaterialApp(
          navigatorKey: _navigatorKey,
          title: 'Seguimiento de egresados',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: appBlue,
              brightness: Brightness.light,
            ),
            fontFamily: 'Roboto',
            scaffoldBackgroundColor: appPageBackground,
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            colorScheme: ColorScheme.fromSeed(
              seedColor: appBlue,
              brightness: Brightness.dark,
            ),
            fontFamily: 'Roboto',
          ),
          themeMode: _settings.themeMode,
          builder: (context, child) {
            final media = MediaQuery.of(context);
            return MediaQuery(
              data: media.copyWith(
                textScaler: TextScaler.linear(_settings.largeText ? 1.15 : 1),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: SplashScreen(
            authService: _authService,
            appSettings: _settings,
            registryService: widget.registryService,
            messagingService: widget.messagingService,
          ),
        );
      },
    );
  }
}
