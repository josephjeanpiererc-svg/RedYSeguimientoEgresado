import 'dart:async';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../services/messaging_service.dart';
import '../services/graduate_import_parser.dart';
import '../services/registry_service.dart';
import '../theme/app_colors.dart';
import '../widgets/portal_widgets.dart';
import 'messaging_screens.dart';

class GraduatesScreen extends StatefulWidget {
  const GraduatesScreen({
    super.key,
    required this.registryService,
    required this.messagingService,
    required this.onAddGraduate,
  });

  final RegistryGateway registryService;
  final MessagingGateway messagingService;
  final VoidCallback onAddGraduate;

  @override
  State<GraduatesScreen> createState() => _GraduatesScreenState();
}

class _GraduatesScreenState extends State<GraduatesScreen> {
  final _searchController = TextEditingController();
  late Future<_MessagingDirectory> _directory;
  _MessagingDirectory? _cachedDirectory;
  String _search = '';
  bool _isImporting = false;
  bool _isOpeningChat = false;

  @override
  void initState() {
    super.initState();
    _directory = _loadDirectory();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<_MessagingDirectory> _loadDirectory() async {
    final graduates = await widget.registryService.listRecords('egresado');
    final programs = await widget.registryService.listRecords(
      'programasestudio',
    );
    final messages = await widget.messagingService.listMessages();
    return _MessagingDirectory(
      graduates: graduates,
      programs: programs,
      messages: messages,
    );
  }

  Future<void> _reload() async {
    if (!mounted) return;
    final nextDirectory = _loadDirectory();
    setState(() {
      _directory = nextDirectory;
    });
    try {
      await nextDirectory;
    } catch (error) {
      if (mounted) _showImportMessage('No se pudo actualizar la lista: $error');
    }
  }

  Future<void> _importGraduates() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['xlsx', 'csv'],
    );
    if (file == null || !mounted) return;

    late final GraduateImportData importData;
    try {
      importData = parseGraduateImport(file.name, await file.readAsBytes());
    } catch (error) {
      if (mounted) _showImportMessage('No se pudo leer el archivo: $error');
      return;
    }
    if (!mounted) return;
    final rowStatuses = validateGraduateImportRows(
      importData.rows,
      existingDnis: (_cachedDirectory?.graduates ?? const []).map(
        (graduate) => graduate['dni']?.toString() ?? '',
      ),
      existingProgramIds: (_cachedDirectory?.programs ?? const []).map(
        (program) => program['idprograma']?.toString() ?? '',
      ),
    );
    final validRows = graduateImportValidRows(rowStatuses);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _GraduateImportPreviewDialog(
        importData: importData,
        rowStatuses: rowStatuses,
      ),
    );
    if (confirmed != true || !mounted || validRows.isEmpty) return;

    setState(() => _isImporting = true);
    try {
      final imported = await widget.registryService.importGraduates(validRows);
      if (!mounted) return;
      unawaited(_reload());
      _showImportMessage('$imported egresados importados correctamente.');
    } catch (error) {
      if (mounted) _showImportMessage('No se pudo importar: $error');
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  void _showImportMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openCompose(_MessagingDirectory directory) async {
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ComposeEmailScreen(
          graduates: directory.graduates,
          programs: directory.programs,
          messagingService: widget.messagingService,
        ),
      ),
    );
    if (sent == true && mounted) await _reload();
  }

  Future<void> _openChat(
    _MessagingDirectory directory,
    Map<String, dynamic> graduate,
  ) async {
    if (!mounted || _isOpeningChat) return;
    final id = graduate['idegresado']?.toString() ?? '';
    setState(() => _isOpeningChat = true);
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => MessagingChatScreen(
            graduate: graduate,
            initialMessages: directory.messages
                .where((message) => message['idegresado']?.toString() == id)
                .toList(),
            messagingService: widget.messagingService,
            graduates: directory.graduates,
            programs: directory.programs,
          ),
        ),
      );
      if (!mounted) return;
      await _reload();
    } catch (error) {
      if (mounted) _showImportMessage('No se pudo abrir el chat: $error');
    } finally {
      if (mounted) setState(() => _isOpeningChat = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_MessagingDirectory>(
      future: _directory,
      builder: (context, snapshot) {
        if (snapshot.hasData) _cachedDirectory = snapshot.data;
        final directory = snapshot.data ?? _cachedDirectory;
        if (directory == null && snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _messagingError(snapshot.error!),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _reload,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          );
        }
        if (directory == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final programNames = {
          for (final program in directory.programs)
            program['idprograma']?.toString() ?? '':
                program['nombre']?.toString() ??
                program['idprograma']?.toString() ??
                '',
        };
        final query = _search.toLowerCase();
        final conversations = <String, List<Map<String, dynamic>>>{};
        for (final message in directory.messages) {
          final id = message['idegresado']?.toString() ?? '';
          conversations.putIfAbsent(id, () => []).add(message);
        }
        for (final messages in conversations.values) {
          messages.sort(_compareMessages);
        }
        final visibleGraduates = directory.graduates.where((graduate) {
          final id = graduate['idegresado']?.toString() ?? '';
          final graduateMessages = conversations[id] ?? const [];
          final searchable = <Object?>[
            ...graduate.values,
            programNames[graduate['idprograma']?.toString()],
            graduatePromotionYear(graduate),
            ...graduateMessages.expand((message) => message.values),
          ].join(' ').toLowerCase();
          return searchable.contains(query);
        }).toList();
        final latestCommunicationByGraduate = <String, DateTime>{};
        for (final message in directory.messages) {
          final id = message['idegresado']?.toString().trim() ?? '';
          final date = DateTime.tryParse(
            message['fecha']?.toString().trim() ?? '',
          );
          if (id.isEmpty || date == null) continue;
          final previous = latestCommunicationByGraduate[id];
          if (previous == null || date.isAfter(previous)) {
            latestCommunicationByGraduate[id] = date;
          }
        }
        visibleGraduates.sort((first, second) {
          final firstId = first['idegresado']?.toString().trim() ?? '';
          final secondId = second['idegresado']?.toString().trim() ?? '';
          final firstDate = latestCommunicationByGraduate[firstId];
          final secondDate = latestCommunicationByGraduate[secondId];
          if (firstDate != null && secondDate != null) {
            final byActivity = secondDate.compareTo(firstDate);
            if (byActivity != 0) return byActivity;
          } else if (firstDate != null) {
            return -1;
          } else if (secondDate != null) {
            return 1;
          }
          final byId = firstId.compareTo(secondId);
          if (byId != 0) return byId;
          return graduateFullName(first).compareTo(graduateFullName(second));
        });

        final colors = Theme.of(context).colorScheme;
        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            key: const Key('messagesDirectoryList'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
            children: [
              const InstitutionHero(),
              const SizedBox(height: 20),
              const Text(
                'CORREOS',
                style: TextStyle(
                  color: appBlue,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Conecta con tus egresados',
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Busca egresados y revisa el historial de correo.',
                style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
              ),
              const SizedBox(height: 16),
              TextField(
                key: const Key('graduateSearchField'),
                controller: _searchController,
                onChanged: (value) => setState(() => _search = value.trim()),
                style: TextStyle(color: colors.onSurface),
                decoration: InputDecoration(
                  hintText: 'Buscar por ID, DNI, nombre, carrera o promoción',
                  hintStyle: TextStyle(color: colors.onSurfaceVariant),
                  prefixIcon: Icon(
                    Icons.search,
                    color: colors.onSurfaceVariant,
                  ),
                  suffixIcon: IconButton(
                    tooltip: 'Actualizar egresados y conversaciones',
                    onPressed: _reload,
                    icon: Icon(Icons.refresh, color: colors.onSurfaceVariant),
                  ),
                  filled: true,
                  fillColor: colors.surfaceContainerHighest,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: colors.outline),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: colors.outline),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: colors.primary, width: 2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 46,
                child: FilledButton.icon(
                  key: const Key('composeMassEmailButton'),
                  onPressed: () => _openCompose(directory),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Escribir un correo'),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Tus egresados',
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 42,
                      child: OutlinedButton.icon(
                        key: const Key('importGraduateButton'),
                        onPressed: _isImporting ? null : _importGraduates,
                        icon: _isImporting
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.upload_file, size: 16),
                        label: Text(
                          _isImporting ? 'Importando...' : 'Importar egresado',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SizedBox(
                      height: 42,
                      child: FilledButton.icon(
                        key: const Key('addGraduateButton'),
                        onPressed: widget.onAddGraduate,
                        icon: const Icon(Icons.person_add_alt_1, size: 16),
                        label: const Text(
                          'Agregar egresado',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              for (final graduate in visibleGraduates)
                _GraduateConversationCard(
                  graduate: graduate,
                  program:
                      programNames[graduate['idprograma']?.toString()] ??
                      graduate['idprograma']?.toString() ??
                      'Carrera sin registrar',
                  messages:
                      conversations[graduate['idegresado']?.toString()] ??
                      const [],
                  onWrite: () => _openChat(directory, graduate),
                ),
              if (visibleGraduates.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      'No se encontraron egresados.',
                      style: TextStyle(color: appMuted, fontSize: 12),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _MessagingDirectory {
  const _MessagingDirectory({
    required this.graduates,
    required this.programs,
    required this.messages,
  });

  final List<Map<String, dynamic>> graduates;
  final List<Map<String, dynamic>> programs;
  final List<Map<String, dynamic>> messages;
}

class _GraduateImportPreviewDialog extends StatelessWidget {
  const _GraduateImportPreviewDialog({
    required this.importData,
    required this.rowStatuses,
  });

  final GraduateImportData importData;
  final List<GraduateImportRowStatus> rowStatuses;

  @override
  Widget build(BuildContext context) {
    final previewRows = rowStatuses.take(10).toList();
    final validCount = rowStatuses.where((status) => status.isValid).length;
    final invalidRows = rowStatuses.where((status) => !status.isValid).toList();
    return AlertDialog(
      title: const Text('Vista previa de importación'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(importData.filename),
            const SizedBox(height: 4),
            Text(
              '${rowStatuses.length} filas. '
              '$validCount válidas se enviarán y '
              '${invalidRows.length} inválidas se excluirán. '
              'Se muestran ${previewRows.length}; los IDs y el responsable '
              'se asignarán automáticamente.',
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 220,
              child: SingleChildScrollView(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: [
                      for (final column in graduateImportColumns)
                        DataColumn(label: Text(column)),
                      const DataColumn(label: Text('Estado')),
                    ],
                    rows: [
                      for (final status in previewRows)
                        DataRow(
                          cells: [
                            for (final column in graduateImportColumns)
                              DataCell(
                                Text(
                                  status.record[column] ?? '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            DataCell(
                              Text(
                                status.isValid ? 'Válido' : 'Inválido',
                                style: TextStyle(
                                  color: status.isValid
                                      ? const Color(0xFF247A48)
                                      : Theme.of(context).colorScheme.error,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (invalidRows.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Detalle de filas excluidas:',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              for (final status in invalidRows.take(4))
                Text(
                  'Fila ${status.rowNumber}: ${status.errors.join(' ')}',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 11,
                  ),
                ),
              if (invalidRows.length > 4)
                Text(
                  'Y ${invalidRows.length - 4} fila(s) inválida(s) más.',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 11,
                  ),
                ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: validCount > 0
              ? () => Navigator.of(context).pop(true)
              : null,
          child: Text(
            validCount > 0
                ? 'Importar $validCount válidas'
                : 'Sin filas válidas',
          ),
        ),
      ],
    );
  }
}

class _GraduateConversationCard extends StatelessWidget {
  const _GraduateConversationCard({
    required this.graduate,
    required this.program,
    required this.messages,
    required this.onWrite,
  });

  final Map<String, dynamic> graduate;
  final String program;
  final List<Map<String, dynamic>> messages;
  final VoidCallback onWrite;

  @override
  Widget build(BuildContext context) {
    final latest = messages.isEmpty ? null : messages.last;
    final year = graduatePromotionYear(graduate);
    final details = [
      program,
      if (year.isNotEmpty) 'Promoción $year',
    ].join(' · ');
    final name = graduateFullName(graduate);
    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFDCE3EA),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFD0D8E0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: const Color(0xFFEDF2F7),
                child: Text(
                  graduateInitials(graduate),
                  style: const TextStyle(
                    color: appBlue,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? 'Egresado' : name,
                      style: const TextStyle(
                        color: appNavy,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      details,
                      style: const TextStyle(color: appMuted, fontSize: 10),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${graduate['idegresado'] ?? ''} · DNI ${graduate['dni'] ?? '—'}',
            style: const TextStyle(color: appMuted, fontSize: 10),
          ),
          const SizedBox(height: 4),
          Text(
            graduate['correo']?.toString().isNotEmpty == true
                ? graduate['correo'].toString()
                : 'Sin correo registrado',
            style: const TextStyle(color: appMuted, fontSize: 11),
          ),
          if (latest != null) ...[
            const SizedBox(height: 8),
            Text(
              '${latest['tipo'] == 'enviado' ? 'Enviado' : 'Recibido'}: '
              '${latest['mensaje'] ?? ''}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: appNavy, fontSize: 11),
            ),
          ],
          const SizedBox(height: 8),
          SizedBox(
            height: 34,
            child: FilledButton.icon(
              onPressed: onWrite,
              icon: const Icon(Icons.mail_outline, size: 14),
              label: const Text('Escribirle'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFEDF2F7),
                foregroundColor: appBlue,
                elevation: 0,
                textStyle: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

int _compareMessages(Map<String, dynamic> a, Map<String, dynamic> b) =>
    (DateTime.tryParse(a['fecha']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0))
        .compareTo(
          DateTime.tryParse(b['fecha']?.toString() ?? '') ??
              DateTime.fromMillisecondsSinceEpoch(0),
        );

String _messagingError(Object error) => switch (error) {
  MessagingServiceException(:final message) => message,
  RegistryServiceException(:final message) => message,
  _ => error.toString(),
};
