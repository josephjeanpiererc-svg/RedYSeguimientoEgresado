import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/registry_entity.dart';

abstract interface class RegistryGateway {
  Future<List<Map<String, dynamic>>> listRecords(String entity);

  Future<Map<String, dynamic>> getResponsibleProfile(
    String responsableId,
    String role,
  );

  Future<Map<String, dynamic>> updateResponsibleProfile(
    String responsableId,
    String role,
    Map<String, String> profile,
  );

  Future<Map<String, dynamic>> createRecord(
    String entity,
    Map<String, String> record,
  );

  Future<int> importGraduates(List<Map<String, String>> records);

  Future<Map<String, dynamic>> updateRecord(
    String entity,
    String id,
    Map<String, String> record,
  );

  Future<void> deleteRecord(String entity, String id);
}

class RegistryServiceException implements Exception {
  const RegistryServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

class RegistryService implements RegistryGateway {
  RegistryService({
    http.Client? httpClient,
    String? endpoint,
    Future<String?> Function()? tokenProvider,
    String? Function()? responsableIdProvider,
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
       _tokenProvider = tokenProvider ?? _currentFirebaseIdToken,
       _responsableIdProvider = responsableIdProvider ?? _noResponsibleId;

  final http.Client _httpClient;
  final String _endpoint;
  final Future<String?> Function() _tokenProvider;
  final String? Function() _responsableIdProvider;
  final Duration requestTimeout;

  static Future<String?> _currentFirebaseIdToken() async =>
      FirebaseAuth.instance.currentUser?.getIdToken();

  static String? _noResponsibleId() => null;

  static ({String sheetName, String idField, String role}) _profileRoute(
    String role,
  ) {
    final normalizedRole = role.trim().toLowerCase();
    if (normalizedRole == 'admin' || normalizedRole == 'administrador') {
      return (sheetName: 'admin', idField: 'idadmin', role: 'admin');
    }
    if (const [
      'secretaria',
      'secretaría',
      'secretario',
    ].contains(normalizedRole)) {
      return (
        sheetName: 'secretaria',
        idField: 'idsecretaria',
        role: 'secretaria',
      );
    }
    throw const RegistryServiceException(
      'El rol activo no permite consultar el perfil institucional.',
    );
  }

  static String _requiredSheetName(Map<String, Object?> data) {
    final entity = data['entity'];
    final hoja = data['hoja'];
    final entityName = entity is String ? entity.trim() : '';
    final sheetName = entityName.isNotEmpty
        ? entityName
        : hoja is String
        ? hoja.trim()
        : '';
    if (sheetName.isEmpty) {
      throw const RegistryServiceException(
        'No se puede consultar Google Sheets sin indicar el nombre de la hoja.',
      );
    }
    return sheetName;
  }

  @override
  Future<List<Map<String, dynamic>>> listRecords(String entity) async {
    final response = await _request({
      'action': 'list',
      'entity': entity,
      'hoja': entity,
    }, useGet: true);
    final rows = _extractRows(response);
    if (rows is! List) {
      throw const FormatException(
        'Apps Script no devolvió una lista de registros.',
      );
    }
    return rows.map((row) {
      if (row is! Map) {
        throw const FormatException(
          'Apps Script devolvió un registro con formato inválido.',
        );
      }
      return Map<String, dynamic>.from(row);
    }).toList();
  }

  @override
  Future<Map<String, dynamic>> getResponsibleProfile(
    String responsableId,
    String role,
  ) async {
    final route = _profileRoute(role);
    final response = await _request({
      'action': 'list_profile',
      'entity': route.sheetName,
      'hoja': route.sheetName,
      route.idField: responsableId.trim(),
      'rol': route.role,
    }, useGet: true);
    final rows = _extractRows(response);
    if (rows == null || rows.isEmpty || rows.first is! Map) {
      throw const FormatException(
        'Apps Script no devolvió el perfil del responsable.',
      );
    }
    return Map<String, dynamic>.from(rows.first as Map);
  }

  @override
  Future<Map<String, dynamic>> updateResponsibleProfile(
    String responsableId,
    String role,
    Map<String, String> profile,
  ) async {
    final route = _profileRoute(role);
    final response = await _request({
      'action': 'update_profile',
      'entity': route.sheetName,
      'hoja': route.sheetName,
      route.idField: responsableId.trim(),
      'rol': route.role,
      'datos': profile,
    });
    final data = response['data'];
    return {
      ...profile,
      route.idField: responsableId.trim(),
      'rol': route.role,
      if (data is Map) ...Map<String, dynamic>.from(data),
    };
  }

  static List? _extractRows(Map<String, dynamic> response) {
    const keys = ['data', 'registros', 'rows', 'items', 'resultados'];
    final data = response['data'];
    if (data is Map) {
      for (final key in keys) {
        final value = data[key];
        if (value is List) return value;
      }
      for (final value in data.values) {
        if (value is List) return value;
      }
    }

    final preferred =
        response['data'] ??
        response['registros'] ??
        response['rows'] ??
        response['items'] ??
        response['resultados'];
    if (preferred is List) return preferred;

    for (final key in keys) {
      final value = response[key];
      if (value is List) return value;
    }
    return null;
  }

  @override
  Future<Map<String, dynamic>> createRecord(
    String entity,
    Map<String, String> record,
  ) async {
    final sheetName = _requiredSheetName({'entity': entity, 'hoja': entity});
    final cleanRecord = {
      for (final entry in record.entries) entry.key: entry.value.trim(),
    };
    if (sheetName == 'egresado') {
      for (final field in const ['dni', 'nombres']) {
        if ((cleanRecord[field] ?? '').isEmpty) {
          throw RegistryServiceException(
            'El campo $field es obligatorio para crear un egresado.',
          );
        }
      }
    }
    final responsableId = _responsableIdProvider()?.trim();
    if (responsableId == null || responsableId.isEmpty) {
      throw const RegistryServiceException(
        'No se encontró el ID del usuario en la hoja de perfiles para guardar el registro.',
      );
    }

    if (kDebugMode) {
      debugPrint('Google Apps Script responsableId: $responsableId');
    }
    final response = await _request({
      ...cleanRecord,
      'action': 'create',
      'entity': sheetName,
      'hoja': sheetName,
      'responsableId': responsableId,
      'datos': cleanRecord,
      'record': cleanRecord,
    });
    final idField = _idFieldForEntity(sheetName);
    final data = response['data'];
    final createdRecord =
        _createdRecordFrom(response['record'], idField) ??
        _createdRecordFrom(response['registro'], idField) ??
        _createdRecordFrom(data, idField) ??
        _createdRecordFrom(response['rows'], idField);
    final nestedIds = data is Map ? data['ids'] : null;
    final createdId =
        _createdRecordFrom(response['ids'], idField) ??
        _createdRecordFrom(nestedIds, idField) ??
        _createdRecordFrom(response['id'], idField);
    if (createdRecord != null || createdId != null) {
      return {...cleanRecord, ...?createdRecord, ...?createdId};
    }

    final inserted =
        response['insertados'] ?? (data is Map ? data['insertados'] : null);
    final confirmedInsert =
        inserted is num && inserted >= 1 ||
        inserted is String && (num.tryParse(inserted)?.compareTo(1) ?? -1) >= 0;
    if (_isSuccessful(response['ok']) || confirmedInsert) {
      return {...cleanRecord, ...?createdRecord, ...?createdId};
    }

    throw const FormatException('Apps Script no devolvió el registro creado.');
  }

  static String _idFieldForEntity(String entity) {
    for (final registryEntity in registryEntities) {
      if (registryEntity.name == entity) return registryEntity.idField;
    }
    return 'id';
  }

  static Map<String, dynamic>? _createdRecordFrom(
    Object? value,
    String idField,
  ) {
    if (value is List) {
      if (value.isEmpty) return null;
      value = value.first;
    }
    if (value is Map) return Map<String, dynamic>.from(value);
    if (value is String || value is num) {
      final id = value.toString().trim();
      if (id.isNotEmpty) return {idField: id};
    }
    return null;
  }

  static bool _isSuccessful(Object? value) =>
      value == true || value?.toString().trim().toLowerCase() == 'true';

  static bool _isAtLeastOne(Object? value) {
    final count = value is num ? value : num.tryParse(value?.toString() ?? '');
    return count != null && count >= 1;
  }

  @override
  Future<int> importGraduates(List<Map<String, String>> records) async {
    if (records.isEmpty) {
      throw const RegistryServiceException(
        'Selecciona al menos un egresado para importar.',
      );
    }
    final response = await _request({
      'accion': 'importar',
      'hoja': 'egresado',
      'rows': records,
    });
    final imported = response['imported'];
    if (imported is! num || imported.toInt() != records.length) {
      throw const FormatException(
        'Apps Script no confirmó la importación de todos los egresados.',
      );
    }
    return imported.toInt();
  }

  @override
  Future<Map<String, dynamic>> updateRecord(
    String entity,
    String id,
    Map<String, String> record,
  ) async {
    final sheetName = _requiredSheetName({'entity': entity, 'hoja': entity});
    final cleanId = id.trim();
    if (cleanId.isEmpty) {
      throw const RegistryServiceException(
        'No se encontró el ID del registro que se quiere actualizar.',
      );
    }
    final cleanRecord = {
      for (final entry in record.entries) entry.key: entry.value.trim(),
    };
    for (final field in registryEntityByName(sheetName).fields) {
      if (field.type == RegistryFieldType.date) {
        cleanRecord[field.name] = normalizeRegistryDateValue(
          cleanRecord[field.name] ?? '',
        );
      }
    }
    if (sheetName == 'egresado') {
      for (final field in const ['dni', 'nombres']) {
        if ((cleanRecord[field] ?? '').isEmpty) {
          throw RegistryServiceException(
            'El campo $field es obligatorio para actualizar un egresado.',
          );
        }
      }
    }
    final response = await _request({
      ...cleanRecord,
      'action': 'update',
      'accion': 'editar',
      'entity': sheetName,
      'hoja': sheetName,
      'id': cleanId,
      if (sheetName == 'egresado') 'idegresado': cleanId,
      'datos': cleanRecord,
      'record': cleanRecord,
    });
    final data = response['data'];
    final updated =
        _createdRecordFrom(response['record'], _idFieldForEntity(sheetName)) ??
        _createdRecordFrom(
          response['registro'],
          _idFieldForEntity(sheetName),
        ) ??
        _createdRecordFrom(data, _idFieldForEntity(sheetName));
    if (updated != null) {
      return {
        ...cleanRecord,
        ...updated,
        _idFieldForEntity(sheetName): cleanId,
      };
    }

    final updatedCount =
        response['actualizados'] ?? (data is Map ? data['actualizados'] : null);
    if (_isSuccessful(response['ok']) || _isAtLeastOne(updatedCount)) {
      return {...cleanRecord, _idFieldForEntity(sheetName): cleanId};
    }

    throw const FormatException('Apps Script no confirmó la actualización.');
  }

  @override
  Future<void> deleteRecord(String entity, String id) async {
    await _request({
      'action': 'delete',
      'entity': entity,
      'hoja': entity,
      'id': id,
    });
  }

  Future<Map<String, dynamic>> _request(
    Map<String, Object?> data, {
    bool useGet = false,
  }) async {
    final sheetName = _requiredSheetName(data);
    final token = await _tokenProvider();
    if (token == null || token.isEmpty) {
      throw const RegistryServiceException(
        'Tu sesión expiró. Inicia sesión nuevamente.',
      );
    }
    final endpoint = Uri.tryParse(_endpoint);
    if (endpoint == null || !endpoint.hasScheme || endpoint.host.isEmpty) {
      throw const RegistryServiceException(
        'SHEETS_PROFILE_URL no contiene una URL válida.',
      );
    }
    if (!endpoint.path.endsWith('/exec')) {
      throw const RegistryServiceException(
        'SHEETS_PROFILE_URL debe apuntar a la Web App publicada y terminar en /exec.',
      );
    }

    final requestUri = useGet
        ? endpoint.replace(
            queryParameters: {
              ...endpoint.queryParameters,
              ...Map<String, String>.fromEntries(
                data.entries
                    .where((entry) => entry.value != null)
                    .map(
                      (entry) => MapEntry(entry.key, entry.value!.toString()),
                    ),
              ),
              'action': data['action']?.toString() ?? '',
              'hoja': sheetName,
              'idToken': token,
            },
          )
        : endpoint;
    final request = http.Request(useGet ? 'GET' : 'POST', requestUri)
      ..followRedirects = true
      ..maxRedirects = 5;
    late final String? requestBody;
    if (useGet) {
      request.headers['Accept'] = 'application/json';
      requestBody = null;
    } else {
      final payload = {
        ...data,
        'entity': sheetName,
        'hoja': sheetName,
        'idToken': token,
      };
      requestBody = jsonEncode(payload);
      request
        ..headers['Content-Type'] = 'text/plain; charset=utf-8'
        ..body = requestBody;
    }

    if (kDebugMode) {
      debugPrint(
        'Google Apps Script request: URL=${_urlForLogs(request.url)}, '
        'action=${data['action'] ?? data['accion']}, '
        'entity=$sheetName, hoja=$sheetName.',
      );
      if ((data['action'] == 'create' || data['action'] == 'update') &&
          requestBody != null) {
        final payload = jsonDecode(requestBody) as Map<String, dynamic>;
        debugPrint(
          'Google Apps Script ${data['action']} request JSON: '
          '${jsonEncode({...payload, 'idToken': '[REDACTED]'})}',
        );
      }
    }

    late http.Response response;
    try {
      final stopwatch = Stopwatch()..start();
      final streamed = await _httpClient.send(request).timeout(requestTimeout);
      final finalUrl = streamed.request?.url ?? endpoint;
      final remainingTimeout = requestTimeout - stopwatch.elapsed;
      if (remainingTimeout <= Duration.zero) {
        throw TimeoutException('Se agotó el tiempo de respuesta.');
      }
      response = await http.Response.fromStream(streamed)
          .timeout(remainingTimeout);
      if (response.statusCode == 302) {
        response = await _followAppsScriptContentRedirect(response, endpoint);
      }
      if (kDebugMode) {
        debugPrint(
          'Google Apps Script response: URL=${_urlForLogs(finalUrl)}, '
          'statusCode=${response.statusCode}, '
          'action=${data['action'] ?? data['accion']}, hoja=$sheetName.',
        );
        if (!useGet) {
          final action = data['action'] ?? data['accion'] ?? 'request';
          debugPrint(
            'Google Apps Script $action response body: ${response.body}',
          );
        }
      }
    } on TimeoutException {
      final timeoutDescription = requestTimeout.inSeconds > 0
          ? '${requestTimeout.inSeconds} segundos'
          : '${requestTimeout.inMilliseconds} milisegundos';
      debugPrint(
        'Tiempo de espera agotado consultando Google Apps Script: '
        '$endpoint ($timeoutDescription).',
      );
      throw RegistryServiceException(
        'Google Apps Script no respondió en $timeoutDescription. Inténtalo nuevamente.',
      );
    } on http.ClientException catch (error) {
      throw RegistryServiceException(
        'No se pudo leer la respuesta de Google Sheets: ${error.message}',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw RegistryServiceException(
        'Apps Script respondió con HTTP ${response.statusCode}.',
      );
    }

    final responseBody = response.body.trimLeft();
    final contentType = response.headers['content-type']?.toLowerCase() ?? '';
    if (contentType.contains('text/html') ||
        responseBody.startsWith('<!doctype html') ||
        responseBody.startsWith('<html')) {
      throw const RegistryServiceException(
        'Apps Script devolvió HTML en lugar de JSON. Verifica que SHEETS_PROFILE_URL '
        'sea la URL publicada terminada en /exec y que permita el acceso de la app.',
      );
    }

    final decoded = response.body.length >= 64 * 1024
        ? await compute(_decodeJsonResponse, response.body)
        : jsonDecode(response.body);
    if (decoded is List) {
      return {'rows': decoded};
    }
    if (decoded is! Map) {
      throw const FormatException(
        'La respuesta de Apps Script no tiene el formato esperado.',
      );
    }
    final result = Map<String, dynamic>.from(decoded);
    final responseData = result['data'];
    final confirmedUpdate =
        data['action'] == 'update' &&
        _isAtLeastOne(
          result['actualizados'] ??
              (responseData is Map ? responseData['actualizados'] : null),
        );
    if ((result['ok'] == false ||
            result['ok']?.toString().trim().toLowerCase() == 'false') &&
        !confirmedUpdate) {
      throw RegistryServiceException(
        result['message']?.toString() ??
            'No se pudo completar la operación en Google Sheets.',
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
      throw RegistryServiceException(
        'Apps Script guardó la solicitud, pero la respuesta redirigida '
        'no llegó en ${requestTimeout.inSeconds} segundos.',
      );
    } on http.ClientException catch (error) {
      throw RegistryServiceException(
        'Apps Script guardó la solicitud, pero no se pudo leer su respuesta: '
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

Object? _decodeJsonResponse(String body) => jsonDecode(body);
