import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

abstract interface class MessagingGateway {
  Future<List<Map<String, dynamic>>> listMessages({String? idegresado});

  Future<List<Map<String, dynamic>>> syncMessages(String idegresado);

  Future<void> sendEmail({
    required String idegresado,
    required String correo,
    required String asunto,
    required String mensaje,
  });
}

class MessagingServiceException implements Exception {
  const MessagingServiceException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class MessagingService implements MessagingGateway {
  MessagingService({
    http.Client? httpClient,
    String? endpoint,
    Future<String?> Function()? tokenProvider,
    this.requestTimeout = const Duration(seconds: 30),
  }) : _httpClient = httpClient ?? http.Client(),
       _endpoint =
           endpoint ??
           const String.fromEnvironment(
             'SHEETS_PROFILE_URL',
             defaultValue:
                 'https://script.google.com/macros/s/'
                 'AKfycby_43lviJv6JQ_VZaWaXxqAGXQ2RrPdYdpJOxLHK-hfbGl62FHlFPsBK9lLw-sdERuVtQ/exec',
           ),
       _tokenProvider = tokenProvider ?? _currentFirebaseIdToken;

  final http.Client _httpClient;
  final String _endpoint;
  final Future<String?> Function() _tokenProvider;
  final Duration requestTimeout;

  static Future<String?> _currentFirebaseIdToken() async =>
      FirebaseAuth.instance.currentUser?.getIdToken();

  @override
  Future<List<Map<String, dynamic>>> listMessages({String? idegresado}) async {
    final graduateId = idegresado?.trim();
    final response = await _request({
      'action': 'list',
      'hoja': 'comunicaciones',
      if (graduateId != null && graduateId.isNotEmpty) 'idegresado': graduateId,
    }, method: 'GET');
    return _recordsFrom(response);
  }

  @override
  Future<List<Map<String, dynamic>>> syncMessages(String idegresado) async {
    await _request({
      'accion': 'sincronizar',
      'hoja': 'comunicaciones',
      'idegresado': idegresado,
    });
    return listMessages(idegresado: idegresado);
  }

  @override
  Future<void> sendEmail({
    required String idegresado,
    required String correo,
    required String asunto,
    required String mensaje,
  }) async {
    final recipient = correo.trim();
    if (recipient.isEmpty) {
      throw const MessagingServiceException(
        'El egresado no tiene un correo válido registrado.',
      );
    }
    final requestStartedAt = DateTime.now().toUtc();
    try {
      await _request({
        'accion': 'enviarcorreo',
        'hoja': 'comunicaciones',
        'idegresado': idegresado,
        'correo': recipient,
        'email': recipient,
        'asunto': asunto,
        'mensaje': mensaje,
      });
    } on MessagingServiceException catch (error) {
      if (error.statusCode != 302) rethrow;
      try {
        final messages = await listMessages(idegresado: idegresado);
        if (_wasEmailRecorded(
          messages,
          idegresado: idegresado,
          correo: recipient,
          asunto: asunto,
          mensaje: mensaje,
          notBefore: requestStartedAt.subtract(const Duration(minutes: 2)),
        )) {
          return;
        }
      } on Object catch (verificationError) {
        throw MessagingServiceException(
          'El Apps Script respondió con HTTP 302. No se pudo confirmar si el '
          'correo fue registrado; revisa el historial antes de intentar '
          'enviarlo otra vez. $verificationError',
          statusCode: 302,
        );
      }
      throw const MessagingServiceException(
        'Apps Script respondió con HTTP 302 y no se encontró el correo en el '
        'historial. Verifica el historial antes de intentar enviarlo otra vez.',
        statusCode: 302,
      );
    }
  }

  bool _wasEmailRecorded(
    List<Map<String, dynamic>> messages, {
    required String idegresado,
    required String correo,
    required String asunto,
    required String mensaje,
    required DateTime notBefore,
  }) {
    final notAfter = DateTime.now().toUtc().add(const Duration(minutes: 2));
    return messages.any((message) {
      final type = message['tipo']?.toString().trim().toLowerCase();
      final email = (message['correo'] ?? message['email'])
          ?.toString()
          .trim()
          .toLowerCase();
      final date = DateTime.tryParse(message['fecha']?.toString() ?? '');
      return message['idegresado']?.toString().trim() == idegresado.trim() &&
          type == 'enviado' &&
          email == correo.trim().toLowerCase() &&
          message['asunto']?.toString().trim() == asunto.trim() &&
          message['mensaje']?.toString().trim() == mensaje.trim() &&
          date != null &&
          !date.isBefore(notBefore) &&
          !date.isAfter(notAfter);
    });
  }

  List<Map<String, dynamic>> _recordsFrom(Map<String, dynamic> response) {
    Object? rows =
        response['messages'] ??
        response['data'] ??
        response['registros'] ??
        response['rows'] ??
        response['items'] ??
        response['resultados'];
    if (rows is Map) {
      rows =
          rows['messages'] ??
          rows['data'] ??
          rows['registros'] ??
          rows['rows'] ??
          rows['items'] ??
          rows['resultados'];
    }
    if (rows is! List) {
      throw const FormatException(
        'Apps Script no devolvió una lista de correos.',
      );
    }
    return rows.map((row) {
      if (row is! Map) {
        throw const FormatException(
          'Apps Script devolvió un correo con formato inválido.',
        );
      }
      return Map<String, dynamic>.from(row);
    }).toList();
  }

  Future<Map<String, dynamic>> _request(
    Map<String, Object?> data, {
    String method = 'POST',
  }) async {
    late final String? token;
    try {
      token = await _tokenProvider().timeout(requestTimeout);
    } on TimeoutException {
      throw const MessagingServiceException(
        'La autenticación no respondió a tiempo. Inténtalo nuevamente.',
      );
    }
    if (token == null || token.isEmpty) {
      throw const MessagingServiceException(
        'Tu sesión expiró. Inicia sesión nuevamente.',
      );
    }
    final endpoint = Uri.tryParse(_endpoint);
    if (endpoint == null || !endpoint.hasScheme || endpoint.host.isEmpty) {
      throw const MessagingServiceException(
        'SHEETS_PROFILE_URL no contiene una URL válida.',
      );
    }
    final requestUri = method == 'GET'
        ? endpoint.replace(
            queryParameters: {
              ...endpoint.queryParameters,
              ...data.map((key, value) => MapEntry(key, value.toString())),
              'idToken': token,
            },
          )
        : endpoint;
    final request = http.Request(method, requestUri)
      ..followRedirects = true
      ..maxRedirects = 5;
    if (method == 'GET') {
      request.headers['Accept'] = 'application/json';
    } else {
      request
        ..headers['Content-Type'] = 'text/plain; charset=utf-8'
        ..body = jsonEncode({...data, 'idToken': token});
    }

    if (kDebugMode) {
      debugPrint(
        'Google Apps Script messaging request: '
        'URL=${_urlForLogs(request.url)}, method=$method, '
        'hoja=${data['hoja']}, action=${data['accion'] ?? data['action']}.',
      );
      if (data['accion'] == 'enviarcorreo' && request.body.isNotEmpty) {
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        debugPrint(
          'Google Apps Script enviarcorreo request JSON: '
          '${jsonEncode({...payload, 'idToken': '[REDACTED]'})}',
        );
      }
    }

    late http.Response response;
    try {
      final stopwatch = Stopwatch()..start();
      final streamed = await _httpClient.send(request).timeout(requestTimeout);
      debugPrint(
        'Google Apps Script messaging response: '
        'URL=${_urlForLogs(streamed.request?.url ?? endpoint)}, '
        'statusCode=${streamed.statusCode}',
      );
      final remainingTimeout = requestTimeout - stopwatch.elapsed;
      if (remainingTimeout <= Duration.zero) {
        throw TimeoutException('Se agotó el tiempo de respuesta.');
      }
      response = await http.Response.fromStream(streamed)
          .timeout(remainingTimeout);
      if (response.statusCode == 302) {
        response = await _followAppsScriptContentRedirect(response, endpoint);
      }
    } on TimeoutException {
      throw const MessagingServiceException(
        'Google Apps Script no respondió a tiempo. Inténtalo nuevamente.',
      );
    } on http.ClientException catch (error) {
      throw MessagingServiceException(
        'No se pudo completar la operación de correo: ${error.message}',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw MessagingServiceException(
        'Apps Script respondió con HTTP ${response.statusCode}.',
        statusCode: response.statusCode,
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw const FormatException(
        'La respuesta de mensajería no tiene el formato esperado.',
      );
    }
    final result = Map<String, dynamic>.from(decoded);
    if (result['ok'] == false) {
      throw MessagingServiceException(
        result['message']?.toString() ??
            'No se pudo completar la operación de correo.',
      );
    }
    return result;
  }

  Future<http.Response> _followAppsScriptContentRedirect(
    http.Response redirect,
    Uri endpoint,
  ) async {
    final location = redirect.headers['location'];
    if (location == null || location.trim().isEmpty) return redirect;

    final target = (redirect.request?.url ?? endpoint).resolve(location);
    if (target.scheme != 'https' ||
        target.host != 'script.googleusercontent.com' ||
        !target.path.startsWith('/macros/echo')) {
      return redirect;
    }

    final request = http.Request('GET', target)
      ..followRedirects = true
      ..maxRedirects = 5
      ..headers['Accept'] = 'application/json';
    try {
      final streamed = await _httpClient.send(request).timeout(requestTimeout);
      return await http.Response.fromStream(streamed).timeout(requestTimeout);
    } on TimeoutException {
      throw MessagingServiceException(
        'Apps Script procesó el envío, pero la respuesta redirigida no llegó '
        'en ${requestTimeout.inSeconds} segundos.',
      );
    } on http.ClientException catch (error) {
      throw MessagingServiceException(
        'Apps Script procesó el envío, pero no se pudo leer su respuesta: '
        '${error.message}',
      );
    }
  }

  static Uri _urlForLogs(Uri url) {
    if (!url.queryParameters.containsKey('idToken')) return url;
    return url.replace(
      queryParameters: {...url.queryParameters, 'idToken': '[REDACTED]'},
    );
  }
}
