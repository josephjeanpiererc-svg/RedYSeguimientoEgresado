import 'package:flutter/material.dart';

import '../models/registry_entity.dart';
import '../services/registry_service.dart';
import '../theme/app_colors.dart';
import '../widgets/portal_widgets.dart';

class RegistryHubScreen extends StatelessWidget {
  const RegistryHubScreen({
    super.key,
    required this.registryService,
    required this.isAdmin,
    this.visibleRecordCount = 10,
    this.dateFormat = 'dd/MM/yyyy',
  });

  final RegistryGateway registryService;
  final bool isAdmin;
  final int visibleRecordCount;
  final String dateFormat;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const InstitutionHero(),
          const SizedBox(height: 18),
          const Text(
            'Registros institucionales',
            style: TextStyle(
              color: appNavy,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Selecciona una lista para buscar, revisar detalles o añadir registros.',
            style: TextStyle(color: appMuted, fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 14),
          for (final entity in registryEntities)
            _EntityTile(
              entity: entity,
              canCreate: _canCreateInEntity(entity, isAdmin),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => RegistryListScreen(
                      entity: entity,
                      registryService: registryService,
                      isAdmin: isAdmin,
                      visibleRecordCount: visibleRecordCount,
                      dateFormat: dateFormat,
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _EntityTile extends StatelessWidget {
  const _EntityTile({
    required this.entity,
    required this.canCreate,
    required this.onTap,
  });

  final RegistryEntity entity;
  final bool canCreate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: ListTile(
        key: Key('registry-${entity.name}'),
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFEBF2FD),
          child: Icon(_iconFor(entity.name), color: appBlue, size: 20),
        ),
        title: Text(
          entity.label,
          style: const TextStyle(
            color: appNavy,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          canCreate
              ? 'Ver lista y añadir ${entity.label.toLowerCase()}'
              : 'Ver lista (solo lectura)',
          style: const TextStyle(color: appMuted, fontSize: 10),
        ),
        trailing: const Icon(Icons.chevron_right, color: appMuted),
      ),
    );
  }
}

class RegistryListScreen extends StatefulWidget {
  const RegistryListScreen({
    super.key,
    required this.entity,
    required this.registryService,
    required this.isAdmin,
    this.visibleRecordCount = 10,
    this.dateFormat = 'dd/MM/yyyy',
  });

  final RegistryEntity entity;
  final RegistryGateway registryService;
  final bool isAdmin;
  final int visibleRecordCount;
  final String dateFormat;

  @override
  State<RegistryListScreen> createState() => _RegistryListScreenState();
}

class _RegistryListScreenState extends State<RegistryListScreen> {
  final _searchController = TextEditingController();
  late Future<List<Map<String, dynamic>>> _records;
  String _query = '';
  int _currentPage = 0;
  final ScrollController _listScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _records = widget.registryService.listRecords(widget.entity.name);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _listScrollController.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() {
      _records = widget.registryService.listRecords(widget.entity.name);
    });
    await _records;
  }

  void _goToPage(int page) {
    setState(() => _currentPage = page);
    if (_listScrollController.hasClients) {
      _listScrollController.jumpTo(0);
    }
  }

  Future<void> _openCreate() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => RegistryCreateScreen(
          entity: widget.entity,
          registryService: widget.registryService,
        ),
      ),
    );
    if (created == true && mounted) {
      setState(() {
        _records = widget.registryService.listRecords(widget.entity.name);
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('${widget.entity.label} guardado.')),
        );
    }
  }

  Future<void> _openDetail(Map<String, dynamic> record) async {
    final deleted = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => RegistryDetailScreen(
          entity: widget.entity,
          record: record,
          registryService: widget.registryService,
          isAdmin: widget.isAdmin,
          dateFormat: widget.dateFormat,
          onChanged: () {
            if (!mounted) return;
            setState(() {
              _records = widget.registryService.listRecords(widget.entity.name);
            });
          },
        ),
      ),
    );
    if (deleted == true && mounted) {
      setState(() {
        _records = widget.registryService.listRecords(widget.entity.name);
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Registro eliminado.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = _canCreateInEntity(widget.entity, widget.isAdmin);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.entity.label),
        actions: [
          IconButton(
            tooltip: 'Actualizar lista',
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              key: const Key('registryAddButton'),
              onPressed: _openCreate,
              icon: const Icon(Icons.add),
              label: const Text('Añadir'),
            )
          : null,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
                  child: TextField(
                    key: const Key('registrySearchField'),
                    controller: _searchController,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    onChanged: (value) => setState(() {
                      _query = value.trim().toLowerCase();
                      _currentPage = 0;
                    }),
                    decoration: InputDecoration(
                      hintText:
                          'Buscar por ${widget.entity.idField} o campos clave',
                      hintStyle: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      prefixIcon: Icon(
                        Icons.search,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      filled: true,
                      fillColor: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: Theme.of(context).colorScheme.primary,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: FutureBuilder<List<Map<String, dynamic>>>(
                    future: _records,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snapshot.hasError) {
                        return _ErrorPanel(
                          message: _errorMessage(snapshot.error!),
                          onRetry: _reload,
                        );
                      }
                      final records = (snapshot.data ?? []).where((record) {
                        if (_query.isEmpty) return true;
                        return record.values.any(
                          (value) =>
                              value.toString().toLowerCase().contains(_query),
                        );
                      }).toList();
                      if (records.isEmpty) {
                        return Center(
                          child: Text(
                            _query.isEmpty
                                ? 'Todavía no hay registros.'
                                : 'No se encontraron registros.',
                            style: const TextStyle(color: appMuted),
                          ),
                        );
                      }
                      final pageSize = widget.visibleRecordCount > 0
                          ? widget.visibleRecordCount
                          : 10;
                      final pageCount = (records.length / pageSize).ceil();
                      final page = _currentPage.clamp(0, pageCount - 1);
                      final startIndex = page * pageSize;
                      final endIndex = (startIndex + pageSize)
                          .clamp(0, records.length)
                          .toInt();
                      final pageRecords = records.sublist(startIndex, endIndex);
                      return RefreshIndicator(
                        onRefresh: _reload,
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Mostrando ${startIndex + 1}–$endIndex '
                                      'de ${records.length} registros.',
                                      key: const Key('registryPageRange'),
                                      style: const TextStyle(
                                        color: appMuted,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                  if (pageCount > 1)
                                    Text(
                                      'Página ${page + 1} de $pageCount',
                                      key: const Key('registryPageNumber'),
                                      style: const TextStyle(
                                        color: appMuted,
                                        fontSize: 11,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: ListView.builder(
                                controller: _listScrollController,
                                padding: const EdgeInsets.fromLTRB(
                                  18,
                                  0,
                                  18,
                                  16,
                                ),
                                itemCount: pageRecords.length,
                                itemBuilder: (context, index) {
                                  final record = pageRecords[index];
                                  return _RecordTile(
                                    entity: widget.entity,
                                    record: record,
                                    dateFormat: widget.dateFormat,
                                    onTap: () => _openDetail(record),
                                  );
                                },
                              ),
                            ),
                            if (pageCount > 1)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  4,
                                  12,
                                  8,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    IconButton(
                                      key: const Key(
                                        'registryPreviousPageButton',
                                      ),
                                      tooltip: 'Página anterior',
                                      onPressed: page == 0
                                          ? null
                                          : () => _goToPage(page - 1),
                                      icon: const Icon(
                                        Icons.chevron_left_rounded,
                                      ),
                                    ),
                                    IconButton(
                                      key: const Key('registryNextPageButton'),
                                      tooltip: 'Página siguiente',
                                      onPressed: page >= pageCount - 1
                                          ? null
                                          : () => _goToPage(page + 1),
                                      icon: const Icon(
                                        Icons.chevron_right_rounded,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({
    required this.entity,
    required this.record,
    required this.dateFormat,
    required this.onTap,
  });

  final RegistryEntity entity;
  final Map<String, dynamic> record;
  final String dateFormat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final summary = entity.summaryFields
        .where((field) => (record[field]?.toString() ?? '').isNotEmpty)
        .map(
          (field) =>
              '${entity.labelFor(field)}: ${_formatRegistryValue(entity, field, record[field], dateFormat)}',
        )
        .join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      color: const Color(0xFFDCE3EA),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFD0D8E0)),
      ),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFEDF2F7),
          child: Icon(_iconFor(entity.name), color: appBlue, size: 18),
        ),
        title: Text(
          record[entity.idField]?.toString() ?? '',
          style: const TextStyle(
            color: appNavy,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          summary.isEmpty ? 'Toca para ver el detalle' : summary,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: appMuted, fontSize: 10),
        ),
        trailing: const Icon(Icons.chevron_right, color: appMuted),
      ),
    );
  }
}

String _formatRegistryValue(
  RegistryEntity entity,
  String fieldName,
  Object? value,
  String dateFormat,
) {
  final isDate = entity.fields.any(
    (field) => field.name == fieldName && field.type == RegistryFieldType.date,
  );
  if (!isDate || value == null) return value?.toString() ?? '';
  final date = DateTime.tryParse(value.toString());
  if (date == null) return value.toString();
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return dateFormat == 'yyyy-MM-dd' ? '$year-$month-$day' : '$day/$month/$year';
}

class RegistryDetailScreen extends StatefulWidget {
  const RegistryDetailScreen({
    super.key,
    required this.entity,
    required this.record,
    required this.registryService,
    required this.isAdmin,
    required this.onChanged,
    this.dateFormat = 'dd/MM/yyyy',
  });

  final RegistryEntity entity;
  final Map<String, dynamic> record;
  final RegistryGateway registryService;
  final bool isAdmin;
  final VoidCallback onChanged;
  final String dateFormat;

  @override
  State<RegistryDetailScreen> createState() => _RegistryDetailScreenState();
}

class _RegistryDetailScreenState extends State<RegistryDetailScreen> {
  late Map<String, dynamic> _record;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _record = Map<String, dynamic>.from(widget.record);
  }

  Future<void> _edit() async {
    final updated = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute<Map<String, dynamic>>(
        builder: (_) => RegistryCreateScreen(
          entity: widget.entity,
          registryService: widget.registryService,
          initialRecord: _record,
        ),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _record = updated);
      widget.onChanged();
    }
  }

  Future<void> _delete() async {
    final id = _record[widget.entity.idField]?.toString() ?? '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar registro'),
        content: Text(
          '¿Eliminar el registro $id? Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('confirmDeleteRegistryButton'),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isDeleting = true);
    try {
      await widget.registryService.deleteRecord(widget.entity.name, id);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on RegistryServiceException catch (error) {
      _showError(error.message);
    } on FormatException catch (error) {
      _showError('Respuesta inválida: ${error.message}');
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = _canEditInEntity(widget.entity, widget.isAdmin);
    return Scaffold(
      appBar: AppBar(
        title: Text('Detalle de ${widget.entity.label.toLowerCase()}'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              for (final field in widget.entity.fields)
                if ((_record[field.name]?.toString() ?? '').isNotEmpty)
                  Card(
                    color: Colors.white,
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(13),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            field.label,
                            style: const TextStyle(
                              color: appMuted,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          SelectableText(
                            _formatRegistryValue(
                              widget.entity,
                              field.name,
                              _record[field.name],
                              widget.dateFormat,
                            ),
                            style: const TextStyle(
                              color: appNavy,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              if (canEdit || widget.isAdmin) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    if (canEdit)
                      FilledButton.icon(
                        key: const Key('editRegistryRecordButton'),
                        onPressed: _edit,
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Editar'),
                      ),
                    if (widget.isAdmin)
                      OutlinedButton.icon(
                        key: const Key('deleteRegistryRecordButton'),
                        onPressed: _isDeleting ? null : _delete,
                        icon: _isDeleting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.delete_outline,
                                color: Colors.red,
                              ),
                        label: const Text(
                          'Eliminar',
                          style: TextStyle(color: Colors.red),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class RegistryCreateScreen extends StatefulWidget {
  const RegistryCreateScreen({
    super.key,
    required this.entity,
    required this.registryService,
    this.initialRecord,
  });

  final RegistryEntity entity;
  final RegistryGateway registryService;
  final Map<String, dynamic>? initialRecord;

  @override
  State<RegistryCreateScreen> createState() => _RegistryCreateScreenState();
}

class _RegistryCreateScreenState extends State<RegistryCreateScreen> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, Future<List<Map<String, dynamic>>>> _foreignRecords = {};
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    for (final field in widget.entity.createFields) {
      if (field.name == 'idreposableañadio') continue;
      final initialValue = widget.initialRecord?[field.name]?.toString() ?? '';
      _controllers[field.name] = TextEditingController(
        text: field.type == RegistryFieldType.date
            ? normalizeRegistryDateValue(initialValue)
            : initialValue,
      );
      final foreignEntity = field.foreignEntity;
      if (foreignEntity != null) {
        _foreignRecords.putIfAbsent(
          foreignEntity,
          () => widget.registryService.listRecords(foreignEntity),
        );
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    for (final field in widget.entity.createFields) {
      if (field.foreignEntity != null &&
          field.required &&
          _controllers[field.name]!.text.isEmpty) {
        _showError('Selecciona ${field.label.toLowerCase()} antes de guardar.');
        return;
      }
    }
    setState(() => _isSaving = true);
    try {
      final record = {
        for (final entry in _controllers.entries)
          entry.key: entry.value.text.trim(),
      };
      for (final field in widget.entity.createFields) {
        if (field.type == RegistryFieldType.date) {
          record[field.name] = normalizeRegistryDateValue(
            record[field.name] ?? '',
          );
        }
      }
      final initialRecord = widget.initialRecord;
      if (initialRecord == null) {
        await widget.registryService.createRecord(widget.entity.name, record);
      } else {
        final id =
            initialRecord[widget.entity.idField]?.toString().trim() ?? '';
        if (id.isEmpty) {
          throw const RegistryServiceException(
            'No se encontró el ID del registro que se quiere actualizar.',
          );
        }
        final updated = await widget.registryService.updateRecord(
          widget.entity.name,
          id,
          record,
        );
        if (!mounted) return;
        Navigator.of(context).pop(updated);
        return;
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on RegistryServiceException catch (error) {
      _showError(error.message);
    } on FormatException catch (error) {
      _showError('Respuesta inválida: ${error.message}');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${widget.initialRecord == null ? 'Añadir' : 'Editar'} '
          '${widget.entity.label.toLowerCase()}',
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
              children: [
                const InstitutionHero(),
                const SizedBox(height: 16),
                Text(
                  '${widget.initialRecord == null ? 'Registrar' : 'Editar'} '
                  '${widget.entity.label.toLowerCase()}',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.initialRecord == null
                      ? 'El identificador ${widget.entity.prefix} se genera automáticamente.'
                      : 'ID: ${widget.initialRecord![widget.entity.idField]}',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 14),
                for (final field in widget.entity.createFields)
                  if (field.name != 'idreposableañadio') _buildField(field),
                const SizedBox(height: 8),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    key: Key(
                      widget.initialRecord == null
                          ? 'saveRegistryRecordButton'
                          : 'updateRegistryRecordButton',
                    ),
                    onPressed: _isSaving ? null : _save,
                    child: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            widget.initialRecord == null
                                ? 'Guardar registro'
                                : 'Guardar cambios',
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildField(RegistryField field) {
    if (field.foreignEntity != null) {
      return _buildForeignKeyField(field);
    }
    if (field.options.isNotEmpty) {
      return _buildOptionsField(field);
    }
    final isMultiline = field.type == RegistryFieldType.multiline;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            field.label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          TextFormField(
            key: Key('registryField-${field.name}'),
            controller: _controllers[field.name],
            keyboardType: switch (field.type) {
              RegistryFieldType.number => TextInputType.number,
              RegistryFieldType.email => TextInputType.emailAddress,
              RegistryFieldType.date => TextInputType.datetime,
              _ => TextInputType.text,
            },
            minLines: isMultiline ? 2 : 1,
            maxLines: isMultiline ? 4 : 1,
            decoration: _fieldDecoration(
              hintText: field.type == RegistryFieldType.date
                  ? 'AAAA-MM-DD'
                  : null,
            ),
            validator: (value) {
              final text = value?.trim() ?? '';
              if (field.required && text.isEmpty) {
                return 'Este campo es obligatorio';
              }
              if (text.isEmpty) return null;
              if (field.type == RegistryFieldType.email &&
                  !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)) {
                return 'Ingresa un correo válido';
              }
              if (field.type == RegistryFieldType.number &&
                  num.tryParse(text) == null) {
                return 'Ingresa un número válido';
              }
              if (field.type == RegistryFieldType.date &&
                  !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) {
                return 'Usa el formato AAAA-MM-DD';
              }
              return null;
            },
          ),
        ],
      ),
    );
  }

  Widget _buildOptionsField(RegistryField field) {
    final controller = _controllers[field.name]!;
    final currentValue = controller.text;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            field.label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          DropdownButtonFormField<String>(
            key: Key('registryField-${field.name}'),
            initialValue: field.options.contains(currentValue)
                ? currentValue
                : null,
            isExpanded: true,
            decoration: _fieldDecoration(),
            hint: const Text('Selecciona una opción'),
            items: [
              for (final option in field.options)
                DropdownMenuItem<String>(value: option, child: Text(option)),
            ],
            onChanged: _isSaving
                ? null
                : (value) => controller.text = value ?? '',
            validator: (value) {
              if (field.required && (value ?? '').isEmpty) {
                return 'Este campo es obligatorio';
              }
              return null;
            },
          ),
        ],
      ),
    );
  }

  Widget _buildForeignKeyField(RegistryField field) {
    final foreignEntity = field.foreignEntity!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            field.label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _foreignRecords[foreignEntity],
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return InputDecorator(
                  decoration: _fieldDecoration(),
                  child: const Row(
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 10),
                      Text('Cargando opciones...'),
                    ],
                  ),
                );
              }
              if (snapshot.hasError) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildForeignDropdown(field, const [], enabled: false),
                    Padding(
                      padding: const EdgeInsets.only(top: 4, left: 8),
                      child: Text(
                        'No se pudieron cargar las opciones: '
                        '${_errorMessage(snapshot.error!)}',
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        setState(() {
                          _foreignRecords[foreignEntity] = widget
                              .registryService
                              .listRecords(foreignEntity);
                        });
                      },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Reintentar'),
                    ),
                  ],
                );
              }
              final records = snapshot.data ?? const [];
              final targetEntity = registryEntityByName(foreignEntity);
              final seenIds = <String>{};
              final options = records.where((record) {
                final id = _foreignRecordId(targetEntity, record);
                return id.isNotEmpty && seenIds.add(id);
              }).toList();
              return _buildForeignDropdown(
                field,
                options,
                emptyHint: 'No hay registros disponibles',
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildForeignDropdown(
    RegistryField field,
    List<Map<String, dynamic>> records, {
    bool enabled = true,
    String emptyHint = 'Selecciona una opción',
  }) {
    final targetEntity = registryEntityByName(field.foreignEntity!);
    final selectedId = _controllers[field.name]!.text;
    final hasSelectedOption = records.any(
      (record) => _foreignRecordId(targetEntity, record) == selectedId,
    );
    return DropdownButtonFormField<String>(
      key: Key('registryField-${field.name}'),
      initialValue: hasSelectedOption ? selectedId : null,
      isExpanded: true,
      decoration: _fieldDecoration(),
      hint: Text(records.isEmpty ? emptyHint : 'Selecciona una opción'),
      items: [
        for (final record in records)
          DropdownMenuItem<String>(
            value: _foreignRecordId(targetEntity, record),
            child: Text(
              _foreignRecordLabel(targetEntity, record),
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: enabled && records.isNotEmpty && !_isSaving
          ? (value) => _controllers[field.name]!.text = value ?? ''
          : null,
      validator: (value) {
        if (field.required && (value ?? '').isEmpty) {
          return 'Este campo es obligatorio';
        }
        return null;
      },
    );
  }

  InputDecoration _fieldDecoration({String? hintText}) {
    final colors = Theme.of(context).colorScheme;
    return InputDecoration(
      hintText: hintText,
      hintStyle: TextStyle(color: colors.onSurfaceVariant),
      filled: true,
      fillColor: colors.surfaceContainerHighest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: colors.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: colors.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: colors.primary, width: 2),
      ),
    );
  }

  String _foreignRecordId(RegistryEntity entity, Map<String, dynamic> record) =>
      record[entity.idField]?.toString().trim() ?? '';

  String _foreignRecordLabel(
    RegistryEntity entity,
    Map<String, dynamic> record,
  ) {
    final summary = entity.summaryFields
        .map((field) => record[field]?.toString().trim() ?? '')
        .where((value) => value.isNotEmpty)
        .take(2)
        .join(' - ');
    final id = _foreignRecordId(entity, record);
    return summary.isEmpty ? id : '$summary ($id)';
  }
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}

String _errorMessage(Object error) => switch (error) {
  RegistryServiceException(:final message) => message,
  _ => error.toString(),
};

bool _canCreateInEntity(RegistryEntity entity, bool isAdmin) =>
    isAdmin ||
    (entity.name != 'programasestudio' && entity.name != 'modulospractica');

bool _canEditInEntity(RegistryEntity entity, bool isAdmin) =>
    _canCreateInEntity(entity, isAdmin);

IconData _iconFor(String entity) => switch (entity) {
  'egresado' => Icons.school_outlined,
  'programasestudio' => Icons.menu_book_outlined,
  'empresas' => Icons.business_outlined,
  'seguimientos' => Icons.track_changes_outlined,
  'modulospractica' => Icons.view_module_outlined,
  'cartaspresentacion' => Icons.description_outlined,
  'practicas' => Icons.work_outline,
  'procesostitulacion' => Icons.workspace_premium_outlined,
  'controlhoras' => Icons.schedule_outlined,
  _ => Icons.folder_outlined,
};
