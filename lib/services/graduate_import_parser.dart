import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:excel/excel.dart';

const graduateImportColumns = <String>[
  'idprograma',
  'dni',
  'nombres',
  'apellidopaterno',
  'apellidomaterno',
  'telefono',
  'correo',
  'anioingreso',
  'fechaegreso',
  'estadoacademico',
  'estadoseguimiento',
];

const _requiredGraduateColumns = <String>[
  'idprograma',
  'dni',
  'nombres',
  'apellidopaterno',
];

const _generatedGraduateColumns = <String>{'idegresado', 'idreposableañadio'};

class GraduateImportData {
  const GraduateImportData({required this.filename, required this.rows});

  final String filename;
  final List<Map<String, String>> rows;
}

class GraduateImportRowStatus {
  const GraduateImportRowStatus({
    required this.rowNumber,
    required this.record,
    required this.errors,
  });

  final int rowNumber;
  final Map<String, String> record;
  final List<String> errors;

  bool get isValid => errors.isEmpty;
}

GraduateImportData parseGraduateImport(String filename, List<int> bytes) {
  final extension = filename.split('.').last.toLowerCase();
  final List<List<Object?>> sourceRows;
  if (extension == 'csv') {
    final text = utf8.decode(bytes).replaceFirst('\uFEFF', '');
    sourceRows = Csv().decode(text);
  } else if (extension == 'xlsx') {
    final workbook = Excel.decodeBytes(bytes);
    if (workbook.tables.isEmpty) {
      throw const FormatException('El archivo Excel no contiene hojas.');
    }
    final sheet = workbook.tables[workbook.tables.keys.first];
    if (sheet == null) {
      throw const FormatException('No se pudo leer la primera hoja del Excel.');
    }
    sourceRows = sheet.rows
        .map(
          (row) => row
              .map((cell) => _excelCellText(cell?.value))
              .toList(growable: false),
        )
        .toList(growable: false);
  } else {
    throw const FormatException('Selecciona un archivo .xlsx o .csv.');
  }

  final headerIndex = sourceRows.indexWhere(
    (row) => row.any((cell) => cell?.toString().trim().isNotEmpty ?? false),
  );
  if (headerIndex < 0) {
    throw const FormatException('El archivo no contiene encabezados.');
  }

  final headers = sourceRows[headerIndex]
      .map((cell) => _normalizeHeader(cell?.toString() ?? ''))
      .toList(growable: false);
  final indexes = <String, int>{};
  for (var index = 0; index < headers.length; index++) {
    final header = headers[index];
    if (header.isEmpty) continue;
    if (!graduateImportColumns.contains(header) &&
        !_generatedGraduateColumns.contains(header)) {
      throw FormatException('La columna "$header" no pertenece a egresado.');
    }
    if (indexes.containsKey(header)) {
      throw FormatException('El encabezado "$header" está repetido.');
    }
    indexes[header] = index;
  }

  final missingColumns = _requiredGraduateColumns
      .where((column) => !indexes.containsKey(column))
      .toList();
  if (missingColumns.isNotEmpty) {
    throw FormatException(
      'Faltan columnas obligatorias: ${missingColumns.join(', ')}.',
    );
  }

  final rows = <Map<String, String>>[];
  for (
    var rowIndex = headerIndex + 1;
    rowIndex < sourceRows.length;
    rowIndex++
  ) {
    final source = sourceRows[rowIndex];
    if (source.every((cell) => cell?.toString().trim().isEmpty ?? true)) {
      continue;
    }
    for (
      var index = 0;
      index < headers.length && index < source.length;
      index++
    ) {
      if (headers[index].isEmpty &&
          (source[index]?.toString().trim().isNotEmpty ?? false)) {
        throw FormatException(
          'La fila ${rowIndex + 1} contiene datos en una columna sin encabezado.',
        );
      }
    }
    if (source.length > headers.length &&
        source
            .skip(headers.length)
            .any((cell) => cell?.toString().trim().isNotEmpty ?? false)) {
      throw FormatException(
        'La fila ${rowIndex + 1} contiene datos sin encabezado.',
      );
    }

    final record = <String, String>{};
    for (final column in graduateImportColumns) {
      final columnIndex = indexes[column];
      final value = columnIndex == null || columnIndex >= source.length
          ? ''
          : _cellText(source[columnIndex]);
      record[column] = value.trim();
    }
    rows.add(record);
  }

  if (rows.isEmpty) {
    throw const FormatException('El archivo no contiene filas para importar.');
  }
  return GraduateImportData(filename: filename, rows: rows);
}

List<GraduateImportRowStatus> validateGraduateImportRows(
  List<Map<String, String>> rows, {
  Iterable<String> existingDnis = const [],
  Iterable<String>? existingProgramIds,
}) {
  final knownDnis = existingDnis
      .map((dni) => dni.trim())
      .where((dni) => dni.isNotEmpty)
      .toSet();
  final knownProgramIds = existingProgramIds
      ?.map((id) => id.trim())
      .where((id) => id.isNotEmpty)
      .toSet();
  final seenDnis = <String>{};
  final statuses = <GraduateImportRowStatus>[];
  for (var index = 0; index < rows.length; index++) {
    final row = rows[index];
    final rowNumber = index + 2;
    final errors = <String>[];
    for (final column in _requiredGraduateColumns) {
      if ((row[column] ?? '').trim().isEmpty) {
        errors.add('Fila $rowNumber: falta completar $column.');
      }
    }
    final programId = (row['idprograma'] ?? '').trim();
    if (knownProgramIds != null &&
        programId.isNotEmpty &&
        !knownProgramIds.contains(programId)) {
      errors.add(
        'Fila $rowNumber: el programa $programId no existe en programasestudio.',
      );
    }
    final dni = (row['dni'] ?? '').trim();
    if (dni.isNotEmpty) {
      if (knownDnis.contains(dni)) {
        errors.add('Fila $rowNumber: el DNI $dni ya está registrado.');
      } else if (!seenDnis.add(dni)) {
        errors.add('Fila $rowNumber: el DNI $dni está repetido en el archivo.');
      }
    }
    final year = (row['anioingreso'] ?? '').trim();
    if (year.isNotEmpty && !RegExp(r'^\d+(\.\d+)?$').hasMatch(year)) {
      errors.add('Fila $rowNumber: anioingreso debe ser numérico.');
    }
    final graduationDate = (row['fechaegreso'] ?? '').trim();
    if (graduationDate.isNotEmpty &&
        !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(graduationDate)) {
      errors.add('Fila $rowNumber: fechaegreso debe usar AAAA-MM-DD.');
    }
    final email = (row['correo'] ?? '').trim();
    if (email.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      errors.add('Fila $rowNumber: correo no tiene un formato válido.');
    }
    statuses.add(
      GraduateImportRowStatus(
        rowNumber: rowNumber,
        record: row,
        errors: errors,
      ),
    );
  }
  return statuses;
}

List<Map<String, String>> graduateImportValidRows(
  Iterable<GraduateImportRowStatus> statuses,
) => statuses
    .where((status) => status.isValid)
    .map((status) => status.record)
    .toList();

String _normalizeHeader(String value) =>
    value.replaceFirst('\uFEFF', '').trim().toLowerCase();

String _excelCellText(CellValue? value) {
  return switch (value) {
    null => '',
    TextCellValue() => value.value.text ?? '',
    IntCellValue() => value.value.toString(),
    DoubleCellValue() =>
      value.value == value.value.roundToDouble()
          ? value.value.toInt().toString()
          : value.value.toString(),
    DateCellValue() =>
      '${value.year.toString().padLeft(4, '0')}-'
          '${value.month.toString().padLeft(2, '0')}-'
          '${value.day.toString().padLeft(2, '0')}',
    DateTimeCellValue() =>
      '${value.year.toString().padLeft(4, '0')}-'
          '${value.month.toString().padLeft(2, '0')}-'
          '${value.day.toString().padLeft(2, '0')}',
    BoolCellValue() => value.value.toString(),
    FormulaCellValue() => value.formula,
    _ => value.toString(),
  };
}

String _cellText(Object? value) {
  if (value is DateTime) {
    return '${value.year.toString().padLeft(4, '0')}-'
        '${value.month.toString().padLeft(2, '0')}-'
        '${value.day.toString().padLeft(2, '0')}';
  }
  if (value is double && value == value.roundToDouble()) {
    return value.toInt().toString();
  }
  return value?.toString() ?? '';
}
