import 'dart:async';

import 'package:flutter/material.dart';

import '../models/registry_entity.dart';
import '../services/messaging_service.dart';
import '../services/registry_service.dart';
import '../theme/app_colors.dart';
import 'graduates_screen.dart';
import 'registry_screens.dart';

class RegistryOverviewScreen extends StatefulWidget {
  const RegistryOverviewScreen({
    super.key,
    required this.title,
    required this.entities,
    required this.role,
    required this.responsableId,
    required this.registryService,
    this.visibleRecordCount = 10,
    this.dateFormat = 'dd/MM/yyyy',
  });

  final String title;
  final List<String> entities;
  final String role;
  final String responsableId;
  final RegistryGateway registryService;
  final int visibleRecordCount;
  final String dateFormat;

  @override
  State<RegistryOverviewScreen> createState() => _RegistryOverviewScreenState();
}

class _RegistryOverviewScreenState extends State<RegistryOverviewScreen> {
  bool _cargando = false;
  String? _error;
  Map<String, List<Map<String, dynamic>>> _records = {};

  bool get _isAdmin {
    final normalizedRole = widget.role.trim().toLowerCase();
    return normalizedRole == 'admin' || normalizedRole == 'administrador';
  }

  @override
  void initState() {
    super.initState();
    unawaited(_cargarDatos());
  }

  Future<void> _cargarDatos() async {
    if (!mounted || _cargando) return;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final records = await Future.wait(
        widget.entities.map(widget.registryService.listRecords),
      ).timeout(const Duration(seconds: 10));
      if (!mounted) return;
      setState(() => _records = Map.fromIterables(widget.entities, records));
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'No se pudieron cargar los datos: $error');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _openRegistry(String entity) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => RegistryListScreen(
          entity: registryEntityByName(entity),
          registryService: widget.registryService,
          isAdmin: _isAdmin,
          visibleRecordCount: widget.visibleRecordCount,
          dateFormat: widget.dateFormat,
        ),
      ),
    );
    if (mounted) await _cargarDatos();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: _cargando ? null : _cargarDatos,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _cargando ? null : _cargarDatos,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
            )
          : _cargando && _records.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _cargarDatos,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(18),
                children: [
                  if (_cargando) const LinearProgressIndicator(),
                  Text(
                    'Sesión: ${widget.role} · Responsable: ${widget.responsableId}',
                    style: const TextStyle(color: appMuted, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  for (final entityName in widget.entities)
                    _EntityOverviewCard(
                      entity: registryEntityByName(entityName),
                      records: _records[entityName] ?? const [],
                      onManage: () => _openRegistry(entityName),
                    ),
                ],
              ),
            ),
    );
  }
}

class _EntityOverviewCard extends StatelessWidget {
  const _EntityOverviewCard({
    required this.entity,
    required this.records,
    required this.onManage,
  });

  final RegistryEntity entity;
  final List<Map<String, dynamic>> records;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final previews = records.take(3).map((record) {
      final summaryField = entity.summaryFields.isEmpty
          ? entity.idField
          : entity.summaryFields.first;
      final title = record[summaryField]?.toString() ?? '';
      return Text(
        title.isEmpty ? record[entity.idField]?.toString() ?? '' : title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: appMuted, fontSize: 12),
      );
    }).toList();

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              entity.label,
              style: const TextStyle(
                color: appNavy,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${records.length} registro(s)',
              style: const TextStyle(color: appMuted, fontSize: 12),
            ),
            if (previews.isNotEmpty) ...[
              const SizedBox(height: 8),
              ...previews,
            ],
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onManage,
                icon: const Icon(Icons.open_in_new),
                label: const Text('Consultar y gestionar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CommunicationsRouteScreen extends StatelessWidget {
  const CommunicationsRouteScreen({
    super.key,
    required this.role,
    required this.responsableId,
    required this.registryService,
    required this.messagingService,
  });

  final String role;
  final String responsableId;
  final RegistryGateway registryService;
  final MessagingGateway messagingService;

  bool get _isAdmin {
    final normalizedRole = role.trim().toLowerCase();
    return normalizedRole == 'admin' || normalizedRole == 'administrador';
  }

  Future<void> _openGraduateRegistry(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => RegistryListScreen(
          entity: registryEntityByName('egresado'),
          registryService: registryService,
          isAdmin: _isAdmin,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Contacto por correo')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Sesión: $role · Responsable: $responsableId',
                style: const TextStyle(color: appMuted, fontSize: 12),
              ),
            ),
          ),
          Expanded(
            child: GraduatesScreen(
              registryService: registryService,
              messagingService: messagingService,
              onAddGraduate: () => _openGraduateRegistry(context),
            ),
          ),
        ],
      ),
    );
  }
}
