enum RegistryFieldType { text, multiline, number, date, email }

String normalizeRegistryDateValue(String value) {
  final trimmed = value.trim();
  final datePrefix = RegExp(r'^(\d{4}-\d{2}-\d{2})(?:T|$)')
      .firstMatch(trimmed)
      ?.group(1);
  if (datePrefix != null && DateTime.tryParse(datePrefix) != null) {
    return datePrefix;
  }
  final parsed = DateTime.tryParse(trimmed);
  if (parsed == null) return trimmed;
  final month = parsed.month.toString().padLeft(2, '0');
  final day = parsed.day.toString().padLeft(2, '0');
  return '${parsed.year}-$month-$day';
}

class RegistryField {
  const RegistryField({
    required this.name,
    required this.label,
    this.type = RegistryFieldType.text,
    this.required = false,
    this.foreignEntity,
    this.options = const [],
  });

  final String name;
  final String label;
  final RegistryFieldType type;
  final bool required;
  final String? foreignEntity;
  final List<String> options;
}

class RegistryEntity {
  const RegistryEntity({
    required this.name,
    required this.label,
    required this.idField,
    required this.prefix,
    required this.fields,
    required this.summaryFields,
  });

  final String name;
  final String label;
  final String idField;
  final String prefix;
  final List<RegistryField> fields;
  final List<String> summaryFields;

  List<RegistryField> get createFields =>
      fields.where((field) => field.name != idField).toList();

  String labelFor(String fieldName) {
    for (final field in fields) {
      if (field.name == fieldName) return field.label;
    }
    return fieldName;
  }
}

const registryEntities = <RegistryEntity>[
  RegistryEntity(
    name: 'egresado',
    label: 'Egresados',
    idField: 'idegresado',
    prefix: 'EGRE',
    fields: [
      RegistryField(name: 'idegresado', label: 'ID egresado (automático)'),
      RegistryField(
        name: 'idprograma',
        label: 'ID programa',
        required: true,
        foreignEntity: 'programasestudio',
      ),
      RegistryField(name: 'dni', label: 'DNI', required: true),
      RegistryField(name: 'nombres', label: 'Nombres', required: true),
      RegistryField(
        name: 'apellidopaterno',
        label: 'Apellido paterno',
        required: true,
      ),
      RegistryField(name: 'apellidomaterno', label: 'Apellido materno'),
      RegistryField(name: 'telefono', label: 'Teléfono'),
      RegistryField(
        name: 'correo',
        label: 'Correo',
        type: RegistryFieldType.email,
      ),
      RegistryField(
        name: 'anioingreso',
        label: 'Año de ingreso',
        type: RegistryFieldType.number,
      ),
      RegistryField(
        name: 'fechaegreso',
        label: 'Fecha de egreso (AAAA-MM-DD)',
        type: RegistryFieldType.date,
      ),
      RegistryField(
        name: 'estadoacademico',
        label: 'Estado académico',
        options: [
          'Egresado',
          'Bachiller',
          'Titulado',
          'En trámite',
          'No registrado',
        ],
      ),
      RegistryField(
        name: 'estadoseguimiento',
        label: 'Estado de seguimiento',
        options: ['Activo', 'Pendiente', 'Inactivo', 'Observado', 'Completado'],
      ),
      RegistryField(
        name: 'idreposableañadio',
        label: 'Responsable (asignado automáticamente)',
      ),
    ],
    summaryFields: ['nombres', 'apellidopaterno', 'dni', 'idprograma'],
  ),
  RegistryEntity(
    name: 'programasestudio',
    label: 'Programas de estudio',
    idField: 'idprograma',
    prefix: 'PROG',
    fields: [
      RegistryField(name: 'idprograma', label: 'ID programa (automático)'),
      RegistryField(name: 'nombre', label: 'Nombre', required: true),
      RegistryField(
        name: 'duracionanios',
        label: 'Duración (años)',
        type: RegistryFieldType.number,
        required: true,
      ),
      RegistryField(
        name: 'descripcion',
        label: 'Descripción',
        type: RegistryFieldType.multiline,
      ),
    ],
    summaryFields: ['nombre', 'duracionanios'],
  ),
  RegistryEntity(
    name: 'empresas',
    label: 'Empresas',
    idField: 'idempresa',
    prefix: 'EMPR',
    fields: [
      RegistryField(name: 'idempresa', label: 'ID empresa (automático)'),
      RegistryField(name: 'ruc', label: 'RUC'),
      RegistryField(name: 'razonsocial', label: 'Razón social', required: true),
      RegistryField(name: 'rubro', label: 'Rubro'),
      RegistryField(
        name: 'direccion',
        label: 'Dirección',
        type: RegistryFieldType.multiline,
      ),
      RegistryField(name: 'telefono', label: 'Teléfono'),
      RegistryField(
        name: 'correo',
        label: 'Correo',
        type: RegistryFieldType.email,
      ),
    ],
    summaryFields: ['razonsocial', 'ruc', 'rubro'],
  ),
  RegistryEntity(
    name: 'seguimientos',
    label: 'Seguimientos',
    idField: 'idseguimiento',
    prefix: 'SEGU',
    fields: [
      RegistryField(
        name: 'idseguimiento',
        label: 'ID seguimiento (automático)',
      ),
      RegistryField(
        name: 'idegresado',
        label: 'ID egresado',
        required: true,
        foreignEntity: 'egresado',
      ),
      RegistryField(
        name: 'fechacontacto',
        label: 'Fecha de contacto (AAAA-MM-DD)',
        type: RegistryFieldType.date,
        required: true,
      ),
      RegistryField(name: 'mediocontacto', label: 'Medio de contacto'),
      RegistryField(name: 'resultado', label: 'Resultado', required: true),
      RegistryField(
        name: 'observaciones',
        label: 'Observaciones',
        type: RegistryFieldType.multiline,
      ),
    ],
    summaryFields: ['idegresado', 'fechacontacto', 'resultado'],
  ),
  RegistryEntity(
    name: 'modulospractica',
    label: 'Módulos de práctica',
    idField: 'idmodulo',
    prefix: 'MOD',
    fields: [
      RegistryField(name: 'idmodulo', label: 'ID módulo (automático)'),
      RegistryField(
        name: 'idprograma',
        label: 'ID programa',
        required: true,
        foreignEntity: 'programasestudio',
      ),
      RegistryField(name: 'nombre', label: 'Nombre', required: true),
      RegistryField(
        name: 'numeromodulo',
        label: 'Número de módulo',
        type: RegistryFieldType.number,
        required: true,
      ),
      RegistryField(
        name: 'horasrequeridas',
        label: 'Horas requeridas',
        type: RegistryFieldType.number,
        required: true,
      ),
    ],
    summaryFields: ['nombre', 'idprograma', 'numeromodulo'],
  ),
  RegistryEntity(
    name: 'cartaspresentacion',
    label: 'Cartas de presentación',
    idField: 'idcarta',
    prefix: 'CART',
    fields: [
      RegistryField(name: 'idcarta', label: 'ID carta (automático)'),
      RegistryField(
        name: 'idegresado',
        label: 'ID egresado',
        required: true,
        foreignEntity: 'egresado',
      ),
      RegistryField(
        name: 'idempresa',
        label: 'ID empresa',
        required: true,
        foreignEntity: 'empresas',
      ),
      RegistryField(
        name: 'fechaemision',
        label: 'Fecha de emisión (AAAA-MM-DD)',
        type: RegistryFieldType.date,
        required: true,
      ),
      RegistryField(name: 'numerocarta', label: 'Número de carta'),
      RegistryField(name: 'estado', label: 'Estado'),
    ],
    summaryFields: ['idegresado', 'idempresa', 'numerocarta'],
  ),
  RegistryEntity(
    name: 'practicas',
    label: 'Prácticas',
    idField: 'idpractica',
    prefix: 'PRAC',
    fields: [
      RegistryField(name: 'idpractica', label: 'ID práctica (automático)'),
      RegistryField(
        name: 'idegresado',
        label: 'ID egresado',
        required: true,
        foreignEntity: 'egresado',
      ),
      RegistryField(
        name: 'idempresa',
        label: 'ID empresa',
        required: true,
        foreignEntity: 'empresas',
      ),
      RegistryField(
        name: 'idmodulo',
        label: 'ID módulo',
        required: true,
        foreignEntity: 'modulospractica',
      ),
      RegistryField(
        name: 'idcarta',
        label: 'ID carta',
        foreignEntity: 'cartaspresentacion',
      ),
      RegistryField(
        name: 'fechainicio',
        label: 'Fecha de inicio (AAAA-MM-DD)',
        type: RegistryFieldType.date,
        required: true,
      ),
      RegistryField(
        name: 'fechafin',
        label: 'Fecha de fin (AAAA-MM-DD)',
        type: RegistryFieldType.date,
      ),
      RegistryField(
        name: 'horasrealizadas',
        label: 'Horas realizadas',
        type: RegistryFieldType.number,
      ),
      RegistryField(name: 'estado', label: 'Estado'),
    ],
    summaryFields: ['idegresado', 'idempresa', 'estado'],
  ),
  RegistryEntity(
    name: 'procesostitulacion',
    label: 'Procesos de titulación',
    idField: 'idproceso',
    prefix: 'TITU',
    fields: [
      RegistryField(name: 'idproceso', label: 'ID proceso (automático)'),
      RegistryField(
        name: 'idegresado',
        label: 'ID egresado',
        required: true,
        foreignEntity: 'egresado',
      ),
      RegistryField(name: 'modalidad', label: 'Modalidad', required: true),
      RegistryField(
        name: 'fechainicio',
        label: 'Fecha de inicio (AAAA-MM-DD)',
        type: RegistryFieldType.date,
        required: true,
      ),
      RegistryField(
        name: 'fechatitulacion',
        label: 'Fecha de titulación (AAAA-MM-DD)',
        type: RegistryFieldType.date,
      ),
      RegistryField(name: 'estado', label: 'Estado'),
      RegistryField(
        name: 'observaciones',
        label: 'Observaciones',
        type: RegistryFieldType.multiline,
      ),
    ],
    summaryFields: ['idegresado', 'modalidad', 'estado'],
  ),
  RegistryEntity(
    name: 'controlhoras',
    label: 'Control de horas',
    idField: 'idcontrol',
    prefix: 'CONT',
    fields: [
      RegistryField(name: 'idcontrol', label: 'ID control (automático)'),
      RegistryField(
        name: 'idpractica',
        label: 'ID práctica',
        required: true,
        foreignEntity: 'practicas',
      ),
      RegistryField(
        name: 'fecha',
        label: 'Fecha (AAAA-MM-DD)',
        type: RegistryFieldType.date,
        required: true,
      ),
      RegistryField(
        name: 'horasrealizadas',
        label: 'Horas realizadas',
        type: RegistryFieldType.number,
        required: true,
      ),
      RegistryField(
        name: 'observacion',
        label: 'Observación',
        type: RegistryFieldType.multiline,
      ),
    ],
    summaryFields: ['idpractica', 'fecha', 'horasrealizadas'],
  ),
];

RegistryEntity registryEntityByName(String name) =>
    registryEntities.firstWhere((entity) => entity.name == name);
