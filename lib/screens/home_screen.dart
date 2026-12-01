import 'package:flutter/material.dart';

import '../services/messaging_service.dart';
import '../services/registry_service.dart';
import '../theme/app_colors.dart';
import '../widgets/portal_widgets.dart';
import 'messaging_screens.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.registryService,
    required this.messagingService,
    required this.onOpenDirectory,
    required this.onOpenCommunications,
    required this.onOpenPersonalWork,
    required this.onOpenJobs,
  });

  final RegistryGateway registryService;
  final MessagingGateway messagingService;
  final VoidCallback onOpenDirectory;
  final VoidCallback onOpenCommunications;
  final VoidCallback onOpenPersonalWork;
  final VoidCallback onOpenJobs;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<_RecentGraduate?> _recentGraduate;

  @override
  void initState() {
    super.initState();
    _recentGraduate = _loadRecentGraduate();
  }

  Future<_RecentGraduate?> _loadRecentGraduate() async {
    final graduatesFuture = widget.registryService.listRecords('egresado');
    final programsFuture = widget.registryService.listRecords(
      'programasestudio',
    );
    List<Map<String, dynamic>> messages = [];
    Object? communicationError;
    try {
      messages = await widget.messagingService.listMessages();
    } catch (error) {
      communicationError = error;
    }

    final graduates = await graduatesFuture;
    final programs = await programsFuture;
    if (graduates.isEmpty) return null;

    final graduateIds = graduates
        .map((graduate) => graduate['idegresado']?.toString().trim() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet();
    final latestMessage = _latestRecord(
      messages.where(
        (message) =>
            graduateIds.contains(message['idegresado']?.toString().trim()),
      ),
      const ['fecha', 'fechacomunicacion', 'createdAt', 'timestamp'],
    );

    Map<String, dynamic>? latestFollowUp;
    if (latestMessage == null) {
      try {
        final followUps = await widget.registryService.listRecords(
          'seguimientos',
        );
        latestFollowUp = _latestRecord(
          followUps.where(
            (followUp) =>
                graduateIds.contains(followUp['idegresado']?.toString().trim()),
          ),
          const ['fechacontacto', 'fecha', 'createdAt', 'timestamp'],
        );
      } catch (error) {
        if (communicationError != null) {
          Error.throwWithStackTrace(communicationError, StackTrace.current);
        }
        rethrow;
      }
    }

    final latestGraduateRecord = latestMessage == null && latestFollowUp == null
        ? _latestGraduateByRecordDate(graduates)
        : null;
    if (communicationError != null &&
        latestFollowUp == null &&
        latestGraduateRecord == null) {
      Error.throwWithStackTrace(communicationError, StackTrace.current);
    }

    final activity = latestMessage ?? latestFollowUp ?? latestGraduateRecord;
    final activityId = activity?['idegresado']?.toString().trim();
    Map<String, dynamic>? graduate;
    if (activityId != null) {
      for (final item in graduates) {
        if (item['idegresado']?.toString().trim() == activityId) {
          graduate = item;
          break;
        }
      }
    }
    graduate ??= latestGraduateRecord ?? graduates.last;
    final programNames = {
      for (final program in programs)
        program['idprograma']?.toString() ?? '':
            program['nombre']?.toString() ?? '',
    };
    return _RecentGraduate(
      graduate: graduate,
      programs: programs,
      messages: messages,
      programName:
          programNames[graduate['idprograma']?.toString()] ??
          graduate['idprograma']?.toString() ??
          'No registrado',
      activity: activity,
      isMessage: latestMessage != null,
    );
  }

  Map<String, dynamic>? _latestRecord(
    Iterable<Map<String, dynamic>> records,
    List<String> dateFields,
  ) {
    Map<String, dynamic>? latest;
    DateTime? latestDate;
    for (final record in records) {
      DateTime? date;
      for (final field in dateFields) {
        date = DateTime.tryParse(record[field]?.toString().trim() ?? '');
        if (date != null) break;
      }
      if (date != null && (latestDate == null || date.isAfter(latestDate))) {
        latest = record;
        latestDate = date;
      }
    }
    return latest;
  }

  Map<String, dynamic>? _latestGraduateByRecordDate(
    List<Map<String, dynamic>> graduates,
  ) => _latestRecord(graduates, const [
    'fechaactualizacion',
    'fechaRegistro',
    'fechacreacion',
    'createdAt',
    'updatedAt',
    'timestamp',
  ]);

  String _activityDescription(_RecentGraduate recent) {
    final activity = recent.activity;
    if (activity != null) {
      final detail = recent.isMessage
          ? activity['asunto']?.toString().trim().isNotEmpty == true
                ? activity['asunto'].toString().trim()
                : activity['mensaje']?.toString().trim()
          : activity['resultado']?.toString().trim().isNotEmpty == true
          ? activity['resultado'].toString().trim()
          : activity['observaciones']?.toString().trim();
      if (detail != null && detail.isNotEmpty) {
        return '${recent.isMessage ? 'Último asunto' : 'Último seguimiento'}: $detail';
      }
    }
    final graduate = recent.graduate;
    final status =
        graduate['estadoseguimiento']?.toString().trim().isNotEmpty == true
        ? graduate['estadoseguimiento'].toString().trim()
        : graduate['estadoacademico']?.toString().trim();
    return status == null || status.isEmpty
        ? 'Estado: No registrado'
        : 'Estado: $status';
  }

  Future<void> _openRecentChat(_RecentGraduate recent) async {
    final graduateId = recent.graduate['idegresado']?.toString().trim() ?? '';
    if (graduateId.isEmpty) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MessagingChatScreen(
          graduate: recent.graduate,
          initialMessages: recent.messages
              .where(
                (message) =>
                    message['idegresado']?.toString().trim() == graduateId,
              )
              .toList(),
          messagingService: widget.messagingService,
          graduates: [recent.graduate],
          programs: recent.programs,
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      _recentGraduate = _loadRecentGraduate();
    });
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const InstitutionHero(),
          const SizedBox(height: 22),
          const Text(
            'ADMINISTRACIÓN',
            style: TextStyle(
              color: appBlue,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Seguimiento al egresado',
            style: TextStyle(
              color: appNavy,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Mantén el vínculo con nuestros egresados.',
            style: TextStyle(color: appMuted, fontSize: 14),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFE0E9F2),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFC9D7E5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Mantengamos el contacto',
                  style: TextStyle(
                    color: appNavy,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  'Invita por correo a actualizar los datos personales y laborales de los egresados.',
                  style: TextStyle(color: appMuted, fontSize: 12, height: 1.4),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: 230,
                  child: FilledButton.icon(
                    onPressed: widget.onOpenCommunications,
                    icon: const Icon(Icons.mail_outline, size: 15),
                    label: const Text('Preparar invitación'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const SectionHeading(title: 'Acciones principales'),
          ActionTile(
            icon: Icons.person_search_outlined,
            title: 'Directorio de egresados',
            subtitle: 'Busca por carrera, nombre o promoción',
            color: const Color(0xFFE6F0FF),
            onTap: widget.onOpenDirectory,
          ),
          ActionTile(
            icon: Icons.mail_outline_rounded,
            title: 'Contacto por correo',
            subtitle: 'Envía invitaciones y da seguimiento',
            color: const Color(0xFFE5F3EE),
            onTap: widget.onOpenCommunications,
          ),
          ActionTile(
            icon: Icons.badge_outlined,
            title: 'Datos personales y laborales',
            subtitle: 'Consulta datos y revisa su actualización',
            color: const Color(0xFFFFF1D9),
            onTap: widget.onOpenPersonalWork,
          ),
          ActionTile(
            icon: Icons.work_outline_rounded,
            title: 'Bolsa de trabajo',
            subtitle: 'Gestiona oportunidades laborales',
            color: const Color(0xFFEAE5F8),
            onTap: widget.onOpenJobs,
          ),
          const SizedBox(height: 18),
          const SectionHeading(title: 'Seguimiento reciente'),
          FutureBuilder<_RecentGraduate?>(
            future: _recentGraduate,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                );
              }
              if (snapshot.hasError) {
                return InfoCard(
                  icon: Icons.warning_amber_outlined,
                  title: 'No se pudo cargar el seguimiento',
                  description: snapshot.error.toString(),
                  actionLabel: 'Reintentar',
                  onTap: () => setState(() {
                    _recentGraduate = _loadRecentGraduate();
                  }),
                );
              }
              final recent = snapshot.data;
              if (recent == null) {
                return Card(
                  color: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: Color(0xFFD0D8E0)),
                  ),
                  child: const ListTile(
                    leading: Icon(
                      Icons.account_circle_outlined,
                      color: appBlue,
                    ),
                    title: Text(
                      'Sin egresados registrados',
                      style: TextStyle(
                        color: appNavy,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      'Cuando haya registros, aparecerá aquí la actividad más reciente.',
                    ),
                  ),
                );
              }
              final graduate = recent.graduate;
              final name =
                  [
                        graduate['nombres'],
                        graduate['apellidopaterno'],
                        graduate['apellidomaterno'],
                      ]
                      .where(
                        (part) =>
                            part != null && part.toString().trim().isNotEmpty,
                      )
                      .join(' ');
              final promotion = _promotionYear(graduate);
              final email =
                  graduate['correo']?.toString().trim().isNotEmpty == true
                  ? graduate['correo'].toString().trim()
                  : graduate['email']?.toString().trim() ?? '';
              return InfoCard(
                icon: Icons.account_circle_outlined,
                title: name.isEmpty ? 'Egresado sin nombre' : name,
                description:
                    '${recent.programName} · promoción ${promotion.isEmpty ? 'No registrada' : promotion}\n'
                    '${_activityDescription(recent)}\n'
                    'Correo: ${email.isEmpty ? 'No registrado' : email}',
                actionLabel: 'Contactar por correo',
                onTap: () => _openRecentChat(recent),
              );
            },
          ),
          Center(
            child: TextButton(
              onPressed: widget.onOpenDirectory,
              child: const Text(
                'Ver todos los egresados',
                style: TextStyle(
                  color: appBlue,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _RecentGraduate {
  const _RecentGraduate({
    required this.graduate,
    required this.programs,
    required this.messages,
    required this.programName,
    required this.activity,
    required this.isMessage,
  });

  final Map<String, dynamic> graduate;
  final List<Map<String, dynamic>> programs;
  final List<Map<String, dynamic>> messages;
  final String programName;
  final Map<String, dynamic>? activity;
  final bool isMessage;
}

String _promotionYear(Map<String, dynamic> graduate) {
  final graduationDate = graduate['fechaegreso']?.toString().trim() ?? '';
  if (graduationDate.length >= 4 &&
      int.tryParse(graduationDate.substring(0, 4)) != null) {
    return graduationDate.substring(0, 4);
  }
  return graduate['anioingreso']?.toString().trim() ?? '';
}
