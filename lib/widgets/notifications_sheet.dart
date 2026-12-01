import 'package:flutter/material.dart';

import '../services/registry_service.dart';
import '../theme/app_colors.dart';

class NotificationsSheet extends StatefulWidget {
  const NotificationsSheet({
    super.key,
    required this.messages,
    required this.readKeys,
    required this.registryService,
    this.cachedGraduates,
    required this.error,
    required this.onRefresh,
    required this.onOpen,
  });

  final List<Map<String, dynamic>> messages;
  final Set<String> readKeys;
  final RegistryGateway registryService;
  final List<Map<String, dynamic>>? cachedGraduates;
  final Object? error;
  final Future<void> Function() onRefresh;
  final Future<void> Function(Map<String, dynamic>) onOpen;

  @override
  State<NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends State<NotificationsSheet> {
  late Future<List<Map<String, dynamic>>> _graduates;

  @override
  void initState() {
    super.initState();
    _graduates = widget.cachedGraduates == null
        ? _loadGraduates()
        : Future.value(widget.cachedGraduates);
  }

  Future<List<Map<String, dynamic>>> _loadGraduates() async {
    if (widget.messages.isEmpty) return [];
    return widget.registryService
        .listRecords('egresado')
        .timeout(const Duration(seconds: 10));
  }

  String _notificationKey(Map<String, dynamic> message) =>
      message['idcomunicacion']?.toString().trim().isNotEmpty == true
      ? message['idcomunicacion'].toString().trim()
      : message['messageid']?.toString().trim().isNotEmpty == true
      ? message['messageid'].toString().trim()
      : [
          message['idegresado'],
          message['fecha'],
          message['asunto'],
          message['mensaje'],
        ].map((value) => value?.toString().trim() ?? '').join('|');

  String _graduateName(
    Map<String, dynamic> notification,
    List<Map<String, dynamic>> graduates,
  ) {
    final id = notification['idegresado']?.toString().trim() ?? '';
    for (final graduate in graduates) {
      if (graduate['idegresado']?.toString().trim() != id) continue;
      final name =
          [
                graduate['nombres'],
                graduate['apellidopaterno'],
                graduate['apellidomaterno'],
              ]
              .where(
                (part) => part != null && part.toString().trim().isNotEmpty,
              )
              .join(' ');
      if (name.isNotEmpty) return name;
    }
    return id.isEmpty ? 'Egresado' : 'Egresado $id';
  }

  String _notificationExcerpt(Map<String, dynamic> notification) {
    final subject = notification['asunto']?.toString().trim() ?? '';
    final message = notification['mensaje']?.toString().trim() ?? '';
    final excerpt = subject.isNotEmpty ? subject : message;
    if (excerpt.length <= 110) return excerpt;
    return '${excerpt.substring(0, 107)}...';
  }

  String _notificationTime(Object? value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return '';
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day/$month $hour:$minute';
  }

  Future<void> _open(Map<String, dynamic> message) async {
    Navigator.of(context).pop();
    await widget.onOpen(message);
  }

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 0.78,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Notificaciones',
                    style: TextStyle(
                      color: appNavy,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Actualizar notificaciones',
                  onPressed: widget.onRefresh,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
          if (widget.error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Text(
                'No se pudieron actualizar los mensajes: ${widget.error}',
                style: const TextStyle(color: Colors.red, fontSize: 12),
              ),
            ),
          Expanded(
            child: widget.messages.isEmpty
                ? const Center(
                    child: Text(
                      'No hay notificaciones pendientes.',
                      style: TextStyle(color: appMuted),
                    ),
                  )
                : FutureBuilder<List<Map<String, dynamic>>>(
                    future: _graduates,
                    builder: (context, snapshot) {
                      final graduates =
                          snapshot.data ?? widget.cachedGraduates ?? const [];
                      return Column(
                        children: [
                          if (snapshot.hasError)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 8,
                              ),
                              child: Text(
                                'No se pudieron cargar los nombres de egresados. '
                                '${snapshot.error}',
                                style: const TextStyle(
                                  color: Colors.red,
                                  fontSize: 12,
                                ),
                              ),
                            )
                          else if (snapshot.connectionState !=
                                  ConnectionState.done &&
                              widget.cachedGraduates == null)
                            const LinearProgressIndicator(minHeight: 2),
                          Expanded(
                            child: ListView.builder(
                              itemCount: widget.messages.length,
                              itemBuilder: (context, index) {
                                final notification = widget.messages[index];
                                final isRead = widget.readKeys.contains(
                                  _notificationKey(notification),
                                );
                                return ListTile(
                                  key: Key(
                                    'notification-${_notificationKey(notification)}',
                                  ),
                                  onTap: () => _open(notification),
                                  leading: Icon(
                                    isRead
                                        ? Icons.mark_email_read_outlined
                                        : Icons.mark_email_unread_outlined,
                                    color: isRead ? appMuted : appBlue,
                                  ),
                                  title: Text(
                                    _graduateName(notification, graduates),
                                    style: TextStyle(
                                      fontWeight: isRead
                                          ? FontWeight.w500
                                          : FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    [
                                          _notificationExcerpt(notification),
                                          _notificationTime(
                                            notification['fecha'],
                                          ),
                                        ]
                                        .where((part) => part.isNotEmpty)
                                        .join(' · '),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  trailing: TextButton(
                                    onPressed: () => _open(notification),
                                    child: Text(
                                      notification['_notificationType'] ==
                                              'seguimiento'
                                          ? 'Revisar'
                                          : 'Responder',
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
