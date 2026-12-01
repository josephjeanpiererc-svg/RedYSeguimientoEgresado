import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/app_settings.dart';
import '../services/messaging_service.dart';
import '../services/registry_service.dart';
import 'dashboard_screen.dart';
import 'login_screen.dart';
import 'splash_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    required this.authService,
    this.registryService,
    this.messagingService,
    this.appSettings,
  });

  final AuthGateway authService;
  final RegistryGateway? registryService;
  final MessagingGateway? messagingService;
  final AppSettings? appSettings;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late Stream<User?> _authState;

  @override
  void initState() {
    super.initState();
    _authState = widget.authService.authStateChanges;
  }

  @override
  void didUpdateWidget(covariant AuthGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.authService != widget.authService) {
      _authState = widget.authService.authStateChanges;
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _authState,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingScreen();
        }
        if (snapshot.hasError) {
          return _AuthErrorScreen(
            message: 'No se pudo comprobar la sesión: ${snapshot.error}',
            onSignOut: widget.authService.signOut,
          );
        }

        final user = snapshot.data;
        if (user == null) {
          return LoginScreen(authService: widget.authService);
        }

        return ValueListenableBuilder<String?>(
          valueListenable: widget.authService.sessionRole,
          builder: (context, sessionRole, _) => _ProfileGate(
            key: ValueKey(user.uid),
            uid: user.uid,
            expectedRole: sessionRole,
            authService: widget.authService,
            registryService: widget.registryService,
            messagingService: widget.messagingService,
            appSettings: widget.appSettings,
          ),
        );
      },
    );
  }
}

class _ProfileGate extends StatefulWidget {
  const _ProfileGate({
    super.key,
    required this.uid,
    required this.expectedRole,
    required this.authService,
    required this.registryService,
    required this.messagingService,
    required this.appSettings,
  });

  final String uid;
  final String? expectedRole;
  final AuthGateway authService;
  final RegistryGateway? registryService;
  final MessagingGateway? messagingService;
  final AppSettings? appSettings;

  @override
  State<_ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends State<_ProfileGate> {
  late Future<Map<String, dynamic>?> _profile;

  @override
  void initState() {
    super.initState();
    _profile = _loadProfile();
  }

  @override
  void didUpdateWidget(covariant _ProfileGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.expectedRole != null && widget.expectedRole == null) {
      _profile = _loadProfile();
    }
  }

  Future<Map<String, dynamic>?> _loadProfile() =>
      widget.authService.obtenerPerfilPorUid(widget.uid);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _profile,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const LoadingScreen();
        }
        if (snapshot.hasError) {
          return _AuthErrorScreen(
            message: 'No se pudo cargar el perfil: ${snapshot.error}',
            onSignOut: widget.authService.signOut,
          );
        }

        final profile = snapshot.data;
        if (profile == null) {
          return _AuthErrorScreen(
            message:
                'La cuenta inició sesión, pero no tiene un perfil asignado.',
            onSignOut: widget.authService.signOut,
          );
        }

        final role =
            (profile['rol'] ?? profile['role'] ?? profile['hoja'])
                ?.toString()
                .trim()
                .toLowerCase() ??
            '';
        if (role != 'admin' &&
            role != 'administrador' &&
            role != 'usuario' &&
            role != 'secretaria' &&
            role != 'secretaría' &&
            role != 'secretario') {
          return _AuthErrorScreen(
            message:
                'El perfil no contiene un rol reconocido (admin o usuario).',
            onSignOut: widget.authService.signOut,
          );
        }

        final expectedRole = widget.expectedRole?.trim().toLowerCase();
        if (expectedRole != null &&
            expectedRole.isNotEmpty &&
            expectedRole != role) {
          return _AuthErrorScreen(
            message:
                'El rol del usuario no coincide con el perfil de la sesión.',
            onSignOut: widget.authService.signOut,
          );
        }

        final responsibleIdField = role == 'admin' || role == 'administrador'
            ? 'idadmin'
            : 'idsecretaria';
        final responsableId =
            _nonEmptyProfileId(profile[responsibleIdField]) ??
            _nonEmptyProfileId(profile['responsableId']) ??
            '';
        if (responsableId.isEmpty) {
          return _AuthErrorScreen(
            message:
                'El perfil no contiene el identificador $responsibleIdField de la hoja.',
            onSignOut: widget.authService.signOut,
          );
        }

        return DashboardScreen(
          key: ValueKey('${widget.uid}:$role'),
          role: role,
          authService: widget.authService,
          responsableId: responsableId,
          registryService: widget.registryService,
          messagingService: widget.messagingService,
          appSettings: widget.appSettings,
        );
      },
    );
  }
}

String? _nonEmptyProfileId(Object? value) {
  final id = value?.toString().trim();
  return id == null || id.isEmpty ? null : id;
}

class _AuthErrorScreen extends StatelessWidget {
  const _AuthErrorScreen({required this.message, required this.onSignOut});

  final String message;
  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 44,
                  color: Colors.deepOrange,
                ),
                const SizedBox(height: 16),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () async {
                    await onSignOut();
                  },
                  child: const Text('Volver al inicio de sesión'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
