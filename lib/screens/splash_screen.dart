import 'dart:async';

import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/app_settings.dart';
import '../services/messaging_service.dart';
import '../services/registry_service.dart';
import '../theme/app_colors.dart';
import '../widgets/portal_widgets.dart';
import 'auth_gate.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.authService,
    this.appSettings,
    this.registryService,
    this.messagingService,
  });

  final AuthGateway authService;
  final AppSettings? appSettings;
  final RegistryGateway? registryService;
  final MessagingGateway? messagingService;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  late final Timer _loadingTimer;
  bool _showAuthGate = false;

  @override
  void initState() {
    super.initState();
    _loadingTimer = Timer(const Duration(seconds: 2), _showLogin);
  }

  void _showLogin() {
    if (!mounted || _showAuthGate) return;
    setState(() => _showAuthGate = true);
  }

  @override
  void dispose() {
    _loadingTimer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_showAuthGate) return const LoadingScreen();
    return AuthGate(
      authService: widget.authService,
      appSettings: widget.appSettings,
      registryService: widget.registryService,
      messagingService: widget.messagingService,
    );
  }
}

class LoadingScreen extends StatelessWidget {
  const LoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const InstitutionLogo(),
            const SizedBox(height: 32),
            const SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: appBlue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
