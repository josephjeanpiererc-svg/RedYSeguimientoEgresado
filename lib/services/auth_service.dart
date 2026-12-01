import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/secretary_registration.dart';

abstract interface class AuthGateway {
  String? get uid;

  ValueListenable<String?> get sessionRole;

  Stream<User?> get authStateChanges;

  Future<void> signIn(String username, String password);

  Future<void> register(String email, String password);

  Future<void> createSecretary(SecretaryRegistration registration);

  Future<void> signOut();

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  Future<bool> updateEmail({
    required String currentPassword,
    required String newEmail,
  });

  Future<Map<String, dynamic>?> obtenerPerfilPorUsuario(String username);

  Future<Map<String, dynamic>?> obtenerPerfilPorUid(String uid);
}

class AuthServiceException implements Exception {
  const AuthServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AuthService implements AuthGateway {
  AuthService({
    http.Client? httpClient,
    String? profileEndpoint,
    this.profileRequestTimeout = const Duration(seconds: 15),
  })
    : _httpClient = httpClient ?? http.Client(),
      _profileEndpoint =
          profileEndpoint ??
          const String.fromEnvironment(
            'SHEETS_PROFILE_URL',
            defaultValue:
                'https://script.google.com/macros/s/'
                'AKfycby_43lviJv6JQ_VZaWaXxqAGXQ2RrPdYdpJOxLHK-hfbGl62FHlFPsBK9lLw-sdERuVtQ/exec',
          );

  final http.Client _httpClient;
  final Duration profileRequestTimeout;
  final ValueNotifier<String?> _sessionRole = ValueNotifier(null);
  int _sessionRoleRequest = 0;
  final String _profileEndpoint;

  FirebaseAuth get _auth => FirebaseAuth.instance;

  @override
  ValueListenable<String?> get sessionRole => _sessionRole;

  @override
  String? get uid => _auth.currentUser?.uid;

  @override
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  @override
  Future<void> signIn(String username, String password) async {
    final normalizedUsername = username.trim().toLowerCase();
    final account = await obtenerPerfilPorUsuario(normalizedUsername);
    if (account == null) {
      throw const AuthServiceException(
        'No se encontró una cuenta con ese usuario.',
      );
    }

    final email = account['correo']?.toString().trim();
    if (email == null || email.isEmpty) {
      throw const AuthServiceException(
        'La cuenta no tiene un correo asociado para iniciar sesión.',
      );
    }

    final role = _normalizeRole(account['rol']);
    if (role == null) {
      throw const AuthServiceException(
        'El usuario no tiene un rol válido asignado.',
      );
    }

    _sessionRoleRequest++;
    _sessionRole.value = null;
    try {
      await _auth.signInWithEmailAndPassword(email: email, password: password);
    } on FirebaseAuthException catch (error) {
      throw AuthServiceException(_messageFor(error.code));
    }
  }

  @override
  Future<void> register(String email, String password) async {
    try {
      await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (error) {
      throw AuthServiceException(_messageFor(error.code));
    }
  }

  @override
  Future<void> createSecretary(SecretaryRegistration registration) async {
    final adminUser = _auth.currentUser;
    if (adminUser == null) {
      throw const AuthServiceException(
        'Debes iniciar sesión como administrador para crear una Secretaría.',
      );
    }

    FirebaseApp? secondaryApp;
    try {
      final adminIdToken = await adminUser.getIdToken();
      if (adminIdToken == null || adminIdToken.isEmpty) {
        throw const AuthServiceException(
          'No se pudo verificar la sesión de administración.',
        );
      }

      for (final app in Firebase.apps) {
        if (app.name == 'SecondaryAuth') {
          await app.delete();
          break;
        }
      }
      secondaryApp = await Firebase.initializeApp(
        name: 'SecondaryAuth',
        options: Firebase.app().options,
      );
      final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
      UserCredential credential;
      try {
        credential = await secondaryAuth.createUserWithEmailAndPassword(
          email: registration.correo.trim(),
          password: registration.contrasena,
        );
      } on FirebaseAuthException catch (error) {
        if (error.code != 'email-already-in-use') rethrow;
        credential = await secondaryAuth.signInWithEmailAndPassword(
          email: registration.correo.trim(),
          password: registration.contrasena,
        );
      }
      final secretaryUser = credential.user;
      final newUid = secretaryUser?.uid;
      if (secretaryUser == null || newUid == null || newUid.isEmpty) {
        throw const AuthServiceException(
          'Firebase no devolvió el UID de la nueva cuenta.',
        );
      }

      final response = await _postSecretary(
        registration: registration,
        uid: newUid,
        adminIdToken: adminIdToken,
      );
      if (!_isSuccessful(response['ok'])) {
        final message = response['message'] ?? response['mensaje'];
        throw AuthServiceException(
          message?.toString() ??
              'No se pudo guardar la nueva Secretaría en Google Sheets.',
        );
      }
      try {
        await secretaryUser.sendEmailVerification();
      } on FirebaseAuthException catch (error) {
        throw AuthServiceException(
          'La cuenta se creó, pero no se pudo enviar el correo de verificación. '
          '${_messageFor(error.code)}',
        );
      }
    } on FirebaseAuthException catch (error) {
      throw AuthServiceException(_messageFor(error.code));
    } on FirebaseException catch (error) {
      throw AuthServiceException(
        'No se pudo preparar Firebase para crear la cuenta: ${error.message ?? error.code}.',
      );
    } finally {
      if (secondaryApp != null) {
        await secondaryApp.delete();
      }
    }
  }

  @override
  Future<void> signOut() async {
    final signOut = _auth.signOut();
    _sessionRoleRequest++;
    await signOut;
    _sessionRole.value = null;
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AuthServiceException(
        'Tu sesión expiró. Inicia sesión nuevamente.',
      );
    }
    final email = user.email;
    if (email == null || email.trim().isEmpty) {
      throw const AuthServiceException(
        'La cuenta activa no tiene un correo de Firebase válido.',
      );
    }
    try {
      final credential = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (error) {
      if (error.code == 'wrong-password' ||
          error.code == 'invalid-credential') {
        throw const AuthServiceException(
          'La contraseña actual no es correcta.',
        );
      }
      if (error.code == 'weak-password') {
        throw const AuthServiceException(
          'La nueva contraseña debe tener al menos 6 caracteres.',
        );
      }
      throw AuthServiceException(_messageFor(error.code));
    }
  }

  @override
  Future<bool> updateEmail({
    required String currentPassword,
    required String newEmail,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AuthServiceException(
        'Tu sesión expiró. Inicia sesión nuevamente.',
      );
    }
    final currentEmail = user.email;
    if (currentEmail == null || currentEmail.trim().isEmpty) {
      throw const AuthServiceException(
        'La cuenta activa no tiene un correo de Firebase válido.',
      );
    }
    try {
      await user.reload();
      final refreshedEmail = _auth.currentUser?.email?.trim().toLowerCase();
      if (refreshedEmail == newEmail.trim().toLowerCase()) return true;
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(
          email: currentEmail,
          password: currentPassword,
        ),
      );
      await user.verifyBeforeUpdateEmail(newEmail.trim());
      return false;
    } on FirebaseAuthException catch (error) {
      if (error.code == 'wrong-password' ||
          error.code == 'invalid-credential') {
        throw const AuthServiceException(
          'La contraseña actual no es correcta.',
        );
      }
      if (error.code == 'email-already-in-use') {
        throw const AuthServiceException(
          'Ese correo ya está asociado a otra cuenta.',
        );
      }
      if (error.code == 'requires-recent-login') {
        throw const AuthServiceException(
          'Vuelve a iniciar sesión antes de cambiar el correo.',
        );
      }
      throw AuthServiceException(_messageFor(error.code));
    }
  }

  @override
  Future<Map<String, dynamic>?> obtenerPerfilPorUsuario(String username) async {
    final normalizedUsername = username.trim().toLowerCase();
    if (normalizedUsername.isEmpty) {
      throw const AuthServiceException('Ingresa tu usuario.');
    }

    final payload = await _requestProfile({'usuario': normalizedUsername});
    if (!_isSuccessful(payload['ok'])) {
      final message = payload['message'] ?? payload['mensaje'];
      if (message != null && message.toString().trim().isNotEmpty) {
        throw AuthServiceException(message.toString());
      }
      return null;
    }

    final profile = _profileFrom(payload);
    final email = payload['correo'] ?? profile['correo'];
    if (email == null || email.toString().trim().isEmpty) {
      throw const FormatException(
        'El Apps Script no devolvió el correo asociado al usuario.',
      );
    }

    return {...payload, ...profile, 'correo': email.toString().trim()};
  }

  @override
  Future<Map<String, dynamic>?> obtenerPerfilPorUid(String uid) async {
    final requestId = ++_sessionRoleRequest;
    final payload = await _requestProfile({'uid': uid});
    if (!_isSuccessful(payload['ok'])) {
      final message = payload['message'] ?? payload['mensaje'];
      if (message != null && message.toString().trim().isNotEmpty) {
        throw StateError(message.toString());
      }
      return null;
    }

    final profile = _profileFrom(payload);
    final roleValue =
        payload['rol'] ??
        payload['role'] ??
        payload['tabla'] ??
        payload['hoja'] ??
        payload['sheet'] ??
        profile['rol'] ??
        profile['role'] ??
        profile['tabla'] ??
        profile['hoja'] ??
        profile['sheet'];
    final role = _normalizeRole(roleValue);
    if (role == null) {
      throw const FormatException(
        'El perfil no indica un rol válido (admin o secretaria).',
      );
    }

    final responsibleIdField = role == 'admin' || role == 'administrador'
        ? 'idadmin'
        : 'idsecretaria';
    final responsableId =
        _nonEmptyProfileValue(profile[responsibleIdField]) ??
        _nonEmptyProfileValue(profile['responsableId']);
    if (responsableId != null) {
      profile[responsibleIdField] = responsableId;
      profile['responsableId'] = responsableId;
    }

    if (kDebugMode) {
      debugPrint(
        'Perfil de Apps Script cargado: ${jsonEncode(_redactProfileValue(payload))}',
      );
      debugPrint(
        'IDs de perfil resueltos: idsecretaria=${profile['idsecretaria'] ?? ''}, '
        'idadmin=${profile['idadmin'] ?? ''}, '
        'responsableId=${profile['responsableId'] ?? ''}.',
      );
    }

    if (requestId == _sessionRoleRequest) _sessionRole.value = role;
    return {...payload, ...profile, 'rol': role};
  }

  Future<Map<String, dynamic>> _requestProfile(
    Map<String, String> queryParameters,
  ) async {
    final endpoint = Uri.tryParse(_profileEndpoint);
    if (endpoint == null || !endpoint.hasScheme || endpoint.host.isEmpty) {
      throw StateError('SHEETS_PROFILE_URL no contiene una URL válida.');
    }

    final uri = endpoint.replace(queryParameters: queryParameters);
    final request = http.Request('GET', uri)
      ..followRedirects = true
      ..maxRedirects = 5;
    late final http.Response response;
    try {
      final streamedResponse = await _httpClient
          .send(request)
          .timeout(profileRequestTimeout);
      response = await http.Response.fromStream(
        streamedResponse,
      ).timeout(profileRequestTimeout);
    } on TimeoutException {
      throw StateError(
        'La consulta de perfil tardó demasiado. Verifica tu conexión e '
        'inténtalo nuevamente.',
      );
    } on http.ClientException catch (error) {
      throw StateError('No se pudo conectar con Apps Script: ${error.message}');
    }

    if (response.statusCode != 200) {
      throw StateError(
        'No se pudo consultar el perfil (HTTP ${response.statusCode}).',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw const FormatException(
        'La respuesta del servicio de perfiles no tiene el formato esperado.',
      );
    }
    final payload = Map<String, dynamic>.from(decoded);
    if (kDebugMode) {
      debugPrint(
        'Respuesta JSON de perfil recibida: '
        '${jsonEncode(_redactProfileValue(payload))}',
      );
    }
    return payload;
  }

  Future<Map<String, dynamic>> _postSecretary({
    required SecretaryRegistration registration,
    required String uid,
    required String adminIdToken,
  }) async {
    final endpoint = Uri.tryParse(_profileEndpoint);
    if (endpoint == null || !endpoint.hasScheme || endpoint.host.isEmpty) {
      throw StateError('SHEETS_PROFILE_URL no contiene una URL válida.');
    }

    final payload = {
      'rol': 'secretaria',
      'uid': uid,
      'idsecretaria': registration.idsecretaria,
      'dni': registration.dni,
      'nombres': registration.nombres,
      'apellidopaterno': registration.apellidopaterno,
      'apellidomaterno': registration.apellidomaterno,
      'telefono': registration.telefono,
      'correo': registration.correo.trim(),
      'areaperteneciente': registration.areaperteneciente,
      'usuario': registration.usuario.trim().toLowerCase(),
      'adminIdToken': adminIdToken,
    };
    final request = http.Request('POST', endpoint)
      ..headers['Content-Type'] = 'text/plain; charset=utf-8'
      ..body = jsonEncode(payload)
      ..followRedirects = true
      ..maxRedirects = 5;

    late final http.Response response;
    try {
      final streamedResponse = await _httpClient.send(request);
      response = await http.Response.fromStream(streamedResponse);
    } on http.ClientException catch (error) {
      throw StateError('No se pudo guardar en Apps Script: ${error.message}');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'No se pudo guardar la nueva Secretaría (HTTP ${response.statusCode}).',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw const FormatException(
        'Apps Script devolvió una respuesta inválida al crear la cuenta.',
      );
    }
    return Map<String, dynamic>.from(decoded);
  }

  Map<String, dynamic> _profileFrom(Map<String, dynamic> payload) {
    final data = _profileMap(payload['data']);
    final nestedDataProfile = _profileMap(data?['perfil']);
    final nestedProfile = _profileMap(payload['perfil']);
    final profile = <String, dynamic>{};

    for (final source in [payload, ?data, ?nestedDataProfile, ?nestedProfile]) {
      source.forEach((key, value) {
        if (_nonEmptyProfileValue(value) != null) {
          profile[key] = value;
        } else if (!profile.containsKey(key)) {
          profile[key] = value;
        }
      });
    }
    return profile;
  }

  Map<String, dynamic>? _profileMap(Object? value) {
    if (value is Map) return Map<String, dynamic>.from(value);
    if (value is List && value.isNotEmpty && value.first is Map) {
      return Map<String, dynamic>.from(value.first as Map);
    }
    return null;
  }

  String? _nonEmptyProfileValue(Object? value) {
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  Object? _redactProfileValue(Object? value, {String? key}) {
    const sensitiveKeys = {
      'dni',
      'correo',
      'email',
      'telefono',
      'nombres',
      'apellidopaterno',
      'apellidomaterno',
      'contrasena',
      'password',
      'clave',
    };
    if (key != null && sensitiveKeys.contains(key.trim().toLowerCase())) {
      return '[REDACTED]';
    }
    if (value is Map) {
      return {
        for (final entry in value.entries)
          entry.key.toString(): _redactProfileValue(
            entry.value,
            key: entry.key.toString(),
          ),
      };
    }
    if (value is List) {
      return value.map(_redactProfileValue).toList();
    }
    return value;
  }

  bool _isSuccessful(Object? value) {
    if (value == true) return true;
    return value?.toString().toLowerCase() == 'true';
  }

  String? _normalizeRole(Object? value) {
    if (value == null) return null;
    final role = value.toString().trim().toLowerCase();
    return switch (role) {
      'admin' => 'admin',
      'administrador' => 'administrador',
      'secretaria' || 'secretaría' || 'secretario' || 'usuario' => 'secretaria',
      _ => null,
    };
  }

  String _messageFor(String code) {
    return switch (code) {
      'invalid-email' => 'El correo asociado a tu usuario no es válido.',
      'wrong-password' ||
      'invalid-credential' => 'El usuario o la contraseña son incorrectos.',
      'user-not-found' =>
        'No existe una cuenta de Firebase asociada a este usuario.',
      'email-already-in-use' => 'Ese correo ya está registrado.',
      'weak-password' => 'La contraseña debe tener al menos 6 caracteres.',
      'network-request-failed' =>
        'No hay conexión. Revisa tu internet e inténtalo de nuevo.',
      _ => 'No se pudo completar la autenticación. Inténtalo nuevamente.',
    };
  }
}
