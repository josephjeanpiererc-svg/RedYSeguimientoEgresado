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
  const MessagingServiceException(this.message);

  final String message;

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
    await _request({
      'accion': 'enviarcorreo',
      'hoja': 'comunicaciones',
      'idegresado': idegresado,
      'correo': recipient,
      'email': recipient,
      'asunto': asunto,
      'mensaje': mensaje,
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

    late final http.Response response;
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

  static Uri _urlForLogs(Uri url) {
    if (!url.queryParameters.containsKey('idToken')) return url;
    return url.replace(
      queryParameters: {...url.queryParameters, 'idToken': '[REDACTED]'},
    );
  }
}
