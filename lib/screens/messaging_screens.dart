import 'dart:async';

import 'package:flutter/material.dart';

import '../services/messaging_service.dart';
import '../theme/app_colors.dart';

class MessagingChatScreen extends StatefulWidget {
  const MessagingChatScreen({
    super.key,
    required this.graduate,
    required this.initialMessages,
    required this.messagingService,
    required this.graduates,
    required this.programs,
  });

  final Map<String, dynamic> graduate;
  final List<Map<String, dynamic>> initialMessages;
  final MessagingGateway messagingService;
  final List<Map<String, dynamic>> graduates;
  final List<Map<String, dynamic>> programs;

  @override
  State<MessagingChatScreen> createState() => _MessagingChatScreenState();
}

class _MessagingChatScreenState extends State<MessagingChatScreen> {
  static const _historyTimeout = Duration(seconds: 35);
  static const _historyRefreshInterval = Duration(seconds: 20);

  late List<Map<String, dynamic>> _messages;
  Timer? _timer;
  bool _isLoadingHistoryRequest = false;
  bool _isLoadingHistory = true;
  bool _isSyncing = false;
  bool _isOpeningCompose = false;
  String? _historyError;
  String? _syncError;

  @override
  void initState() {
    super.initState();
    _messages = _sortedMessages(
      widget.initialMessages
          .where((message) => message['idegresado']?.toString() == _graduateId)
          .toList(),
    );
    _isLoadingHistory = _messages.isEmpty;
    _timer = Timer.periodic(_historyRefreshInterval, (_) {
      if (mounted && !_isLoadingHistoryRequest && !_isSyncing) {
        unawaited(_loadHistory());
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_loadHistory());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _graduateId =>
      widget.graduate['idegresado']?.toString().trim() ?? '';

  Future<void> _loadHistory() async {
    if (!mounted || _isLoadingHistoryRequest || _isSyncing) return;
    _isLoadingHistoryRequest = true;
    setState(() {
      _isLoadingHistory = _messages.isEmpty;
      _historyError = null;
    });
    try {
      if (_graduateId.isEmpty) {
        throw const FormatException('No se indicó el ID del egresado.');
      }
      final history = await widget.messagingService
          .listMessages(idegresado: _graduateId)
          .timeout(_historyTimeout);
      if (!mounted) return;
      setState(() => _messages = _sortedMessages(history));
    } catch (error) {
      if (mounted) setState(() => _historyError = _messageError(error));
    } finally {
      _isLoadingHistoryRequest = false;
      if (mounted) setState(() => _isLoadingHistory = false);
    }
  }

  Future<void> _refresh() async {
    if (!mounted ||
        _isSyncing ||
        _isLoadingHistoryRequest ||
        _graduateId.isEmpty) {
      return;
    }
    setState(() {
      _isSyncing = true;
      _syncError = null;
    });
    try {
      final synchronized = await widget.messagingService
          .syncMessages(_graduateId)
          .timeout(_historyTimeout);
      if (!mounted) return;
      setState(() {
        _messages = _sortedMessages(synchronized);
        _historyError = null;
        _syncError = null;
      });
    } catch (error) {
      if (mounted) setState(() => _syncError = _messageError(error));
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  Future<void> _compose() async {
    if (!mounted || _isOpeningCompose) return;
    setState(() => _isOpeningCompose = true);
    try {
      await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => ComposeEmailScreen(
            graduates: widget.graduates,
            programs: widget.programs,
            messagingService: widget.messagingService,
            initialGraduate: widget.graduate,
          ),
        ),
      );
      if (mounted) await _loadHistory();
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text('No se pudo abrir el formulario: $error')),
          );
      }
    } finally {
      if (mounted) setState(() => _isOpeningCompose = false);
    }
  }

  void _exitChat() {
    if (!mounted) return;
    try {
      final navigator = Navigator.of(context);
      if (navigator.canPop()) navigator.pop();
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text('No se pudo regresar del chat: $error')),
          );
      }
    }
  }

  List<Map<String, dynamic>> _sortedMessages(
    List<Map<String, dynamic>> messages,
  ) => List<Map<String, dynamic>>.from(messages)..sort(_compareMessages);

  Widget _errorNotice(String message, {required VoidCallback onRetry}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Material(
        color: const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(10),
        child: ListTile(
          dense: true,
          leading: const Icon(Icons.warning_amber, color: appNavy, size: 20),
          title: Text(message, style: const TextStyle(fontSize: 12)),
          trailing: IconButton(
            tooltip: 'Reintentar',
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 19),
          ),
        ),
      ),
    );
  }

  Widget _historyView() {
    if (_isLoadingHistory && _messages.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_messages.isEmpty && _historyError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_historyError!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _loadHistory,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar carga'),
              ),
            ],
          ),
        ),
      );
    }
    if (_messages.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          key: const Key('messageHistoryList'),
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 150),
            Center(
              child: Text(
                'Aún no hay correos en esta conversación.',
                style: TextStyle(color: appMuted),
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.builder(
        key: const Key('messageHistoryList'),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        itemCount: _messages.length,
        itemBuilder: (context, index) {
          final message = _messages[index];
          final sent = message['tipo']?.toString().toLowerCase() == 'enviado';
          return _MessageBubble(message: message, sent: sent);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = graduateFullName(widget.graduate);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const Key('chatBackButton'),
          tooltip: 'Regresar',
          onPressed: _exitChat,
          icon: const Icon(Icons.arrow_back),
        ),
        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: const Color(0xFFEDF2F7),
              child: Text(
                graduateInitials(widget.graduate),
                style: const TextStyle(
                  color: appBlue,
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
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16),
                  ),
                  Text(
                    _graduateId,
                    style: const TextStyle(fontSize: 11, color: appMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('syncChatButton'),
            tooltip: _isSyncing
                ? 'Sincronizando correos'
                : 'Sincronizar correos',
            onPressed: _isSyncing ? null : _refresh,
            icon: _isSyncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Column(
              children: [
                if (_historyError != null && _messages.isNotEmpty)
                  _errorNotice(_historyError!, onRetry: _loadHistory),
                if (_syncError != null)
                  _errorNotice(_syncError!, onRetry: _refresh),
                Expanded(child: _historyView()),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  key: const Key('writeEmailFromChatButton'),
                  onPressed: _isOpeningCompose ? null : _compose,
                  icon: const Icon(Icons.mail_outline),
                  label: const Text('Escribir correo'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.sent});

  final Map<String, dynamic> message;
  final bool sent;

  @override
  Widget build(BuildContext context) {
    final color = sent ? const Color(0xFFDCEBFF) : Colors.white;
    final time = _formatMessageDate(message['fecha']);
    return Align(
      alignment: sent ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Container(
          key: Key(
            'messageBubble-${message['idcomunicacion'] ?? message['fecha']}',
          ),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFD4DDE7)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if ((message['asunto']?.toString() ?? '').isNotEmpty)
                Text(
                  message['asunto'].toString(),
                  style: const TextStyle(
                    color: appNavy,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              if ((message['asunto']?.toString() ?? '').isNotEmpty)
                const SizedBox(height: 5),
              SelectableText(message['mensaje']?.toString() ?? ''),
              const SizedBox(height: 7),
              Text(
                '${sent ? 'Enviado' : 'Recibido'} · $time',
                style: const TextStyle(color: appMuted, fontSize: 10),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ComposeEmailScreen extends StatefulWidget {
  const ComposeEmailScreen({
    super.key,
    required this.graduates,
    required this.programs,
    required this.messagingService,
    this.initialGraduate,
  });

  final List<Map<String, dynamic>> graduates;
  final List<Map<String, dynamic>> programs;
  final MessagingGateway messagingService;
  final Map<String, dynamic>? initialGraduate;

  @override
  State<ComposeEmailScreen> createState() => _ComposeEmailScreenState();
}

class _ComposeEmailScreenState extends State<ComposeEmailScreen> {
  final _formKey = GlobalKey<FormState>();
  final _searchController = TextEditingController();
  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();
  final Set<String> _selectedIds = {};
  String? _selectedYear;
  String? _selectedProgram;
  bool _isSending = false;
  int _sentCount = 0;

  @override
  void initState() {
    super.initState();
    final target = widget.initialGraduate;
    final id = target?['idegresado']?.toString();
    if (id != null && id.isNotEmpty) _selectedIds.add(id);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  List<String> get _years {
    final years =
        widget.graduates
            .map(graduatePromotionYear)
            .where((year) => year.isNotEmpty)
            .toSet()
            .toList()
          ..sort((a, b) => b.compareTo(a));
    return years;
  }

  Map<String, String> get _programNames => {
    for (final program in widget.programs)
      if ((program['idprograma']?.toString() ?? '').isNotEmpty)
        program['idprograma'].toString():
            (program['nombre']?.toString() ?? program['idprograma'].toString()),
  };

  List<Map<String, dynamic>> get _visibleGraduates {
    final target = widget.initialGraduate;
    if (target != null) {
      final id = target['idegresado']?.toString();
      return widget.graduates
          .where((graduate) => graduate['idegresado']?.toString() == id)
          .toList();
    }
    final query = _searchController.text.trim().toLowerCase();
    if (_selectedYear == null && _selectedProgram == null && query.isEmpty) {
      return [];
    }
    return widget.graduates.where((graduate) {
      if (_selectedYear != null &&
          graduatePromotionYear(graduate) != _selectedYear) {
        return false;
      }
      if (_selectedProgram != null &&
          graduate['idprograma']?.toString() != _selectedProgram) {
        return false;
      }
      final program = _programNames[graduate['idprograma']?.toString()] ?? '';
      final searchable = [
        graduate['idegresado'],
        graduate['dni'],
        graduate['nombres'],
        graduate['apellidopaterno'],
        graduate['apellidomaterno'],
        graduate['idprograma'],
        program,
        graduatePromotionYear(graduate),
        graduateEmailAddress(graduate),
      ].join(' ').toLowerCase();
      return searchable.contains(query);
    }).toList();
  }

  void _toggleAll(List<Map<String, dynamic>> visible) {
    final eligible = visible
        .where((graduate) => _hasEmail(graduate))
        .map((graduate) => graduate['idegresado'].toString())
        .toList();
    final allSelected =
        eligible.isNotEmpty && eligible.every(_selectedIds.contains);
    setState(() {
      if (allSelected) {
        _selectedIds.removeAll(eligible);
      } else {
        _selectedIds.addAll(eligible);
      }
    });
  }

  Future<void> _send() async {
    try {
      if (_formKey.currentState?.validate() != true) return;
      final selected = widget.graduates
          .where(
            (graduate) =>
                _selectedIds.contains(graduate['idegresado']?.toString()),
          )
          .toList();
      if (selected.isEmpty) {
        _showMessage('Selecciona al menos un egresado con correo registrado.');
        return;
      }

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Confirmar envío'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Se enviará un correo individual a '
                  '${selected.length} egresado(s).',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              key: const Key('confirmSendEmailsButton'),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Enviar'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      setState(() {
        _isSending = true;
        _sentCount = 0;
      });
      final failures = <String>[];
      final sentIds = <String>[];
      for (final graduate in selected) {
        final id = graduate['idegresado']?.toString() ?? '';
        final email = graduateEmailAddress(graduate);
        final name = graduateFullName(graduate);
        final firstName =
            graduate['nombres']?.toString().trim().isNotEmpty == true
            ? graduate['nombres'].toString().trim()
            : name;
        try {
          await widget.messagingService.sendEmail(
            idegresado: id,
            correo: email,
            asunto: _subjectController.text.trim().replaceAll(
              '{nombre}',
              firstName,
            ),
            mensaje: _messageController.text.trim().replaceAll(
              '{nombre}',
              firstName,
            ),
          );
          sentIds.add(id);
          if (mounted) setState(() => _sentCount = sentIds.length);
        } on Object catch (error) {
          failures.add('$name ($id): ${_messageError(error)}');
        }
      }
      if (!mounted) return;
      setState(() {
        _selectedIds.removeAll(sentIds);
        _isSending = false;
      });
      if (failures.isEmpty) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text('Se enviaron ${sentIds.length} correo(s).')),
          );
        Navigator.of(context).pop(true);
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Enviados: ${sentIds.length} de ${selected.length}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [Text(failures.join('\n\n'))],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      );
    } on Object catch (error) {
      if (mounted) _showMessage('No se pudo completar el envío: $error');
    } finally {
      if (mounted && _isSending) {
        setState(() => _isSending = false);
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visibleGraduates;
    final eligible = visible.where(_hasEmail).toList();
    final allSelected =
        eligible.isNotEmpty &&
        eligible.every(
          (graduate) =>
              _selectedIds.contains(graduate['idegresado']?.toString()),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('+ Escribir un correo')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
              children: [
                if (widget.initialGraduate == null) ...[
                  DropdownButtonFormField<String>(
                    key: const Key('composeYearFilter'),
                    initialValue: _selectedYear,
                    isExpanded: true,
                    decoration: _decoration('Año / Promoción'),
                    hint: const Text('Selecciona un año o promoción'),
                    items: [
                      for (final year in _years)
                        DropdownMenuItem(value: year, child: Text(year)),
                    ],
                    onChanged: (value) => setState(() {
                      _selectedYear = value;
                    }),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    key: const Key('composeProgramFilter'),
                    initialValue: _selectedProgram,
                    isExpanded: true,
                    decoration: _decoration('Carrera'),
                    hint: const Text('Selecciona una carrera'),
                    items: [
                      for (final entry in _programNames.entries)
                        DropdownMenuItem(
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                    ],
                    onChanged: (value) => setState(() {
                      _selectedProgram = value;
                    }),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('composeGraduateSearch'),
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    decoration: _decoration('Buscar egresados')
                        .copyWith(prefixIcon: const Icon(Icons.search)),
                  ),
                ] else
                  _selectedGraduateCard(widget.initialGraduate!),
                const SizedBox(height: 12),
                if (widget.initialGraduate == null && visible.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Text(
                      'Selecciona un año, una carrera o busca para mostrar egresados.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: appMuted),
                    ),
                  ),
                if (widget.initialGraduate == null && visible.isNotEmpty) ...[
                  CheckboxListTile(
                    key: const Key('selectAllGraduatesCheckbox'),
                    value: allSelected,
                    onChanged: _isSending ? null : (_) => _toggleAll(visible),
                    title: const Text('Seleccionar todos'),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                  for (final graduate in visible) _graduateCheckbox(graduate),
                ],
                if (widget.initialGraduate != null)
                  Text(
                    'Destinatario: ${_selectedIds.length}',
                    key: const Key('selectedGraduateCount'),
                  )
                else if (visible.isNotEmpty)
                  Text(
                    'Destinatarios seleccionados: ${_selectedIds.length}',
                    key: const Key('selectedGraduateCount'),
                  ),
                const SizedBox(height: 18),
                TextFormField(
                  key: const Key('emailSubjectField'),
                  controller: _subjectController,
                  decoration: _decoration('Asunto'),
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? 'Escribe el asunto del correo'
                      : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  key: const Key('emailMessageField'),
                  controller: _messageController,
                  minLines: 5,
                  maxLines: 10,
                  decoration: _decoration('Mensaje (puedes usar {nombre})')
                      .copyWith(alignLabelWithHint: true),
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? 'Escribe el mensaje del correo'
                      : null,
                ),
                const SizedBox(height: 8),
                const Text(
                  'La etiqueta {nombre} se reemplazará en cada correo.',
                  style: TextStyle(color: appMuted, fontSize: 12),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    key: const Key('sendEmailsButton'),
                    onPressed: _isSending ? null : _send,
                    icon: _isSending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_outlined),
                    label: Text(
                      _isSending
                          ? 'Enviando $_sentCount/${_selectedIds.length}...'
                          : 'Enviar correo (${_selectedIds.length})',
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

  Widget _graduateCheckbox(Map<String, dynamic> graduate) {
    final id = graduate['idegresado']?.toString() ?? '';
    final canSend = _hasEmail(graduate);
    return CheckboxListTile(
      key: Key('composeGraduate-$id'),
      value: _selectedIds.contains(id),
      onChanged: _isSending || !canSend
          ? null
          : (selected) => setState(() {
              if (selected == true) {
                _selectedIds.add(id);
              } else {
                _selectedIds.remove(id);
              }
            }),
      title: Text(graduateFullName(graduate)),
      subtitle: Text(
        canSend
            ? '${graduateEmailAddress(graduate)} · $id'
            : 'No tiene correo registrado · $id',
      ),
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
    );
  }

  Widget _selectedGraduateCard(Map<String, dynamic> graduate) {
    final email = graduateEmailAddress(graduate);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(child: Text(graduateInitials(graduate))),
      title: Text(graduateFullName(graduate)),
      subtitle: Text(
        '${email.isNotEmpty ? email : 'Sin correo'} · '
        '${graduate['idegresado'] ?? ''}',
      ),
    );
  }

  InputDecoration _decoration(String label) {
    final colors = Theme.of(context).colorScheme;
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: colors.onSurfaceVariant),
      floatingLabelStyle: TextStyle(color: colors.primary),
      hintStyle: TextStyle(color: colors.onSurfaceVariant),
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
    );
  }
}

String graduateEmailAddress(Map<String, dynamic> graduate) {
  for (final entry in graduate.entries) {
    if (entry.key.trim().toLowerCase() == 'correo') {
      final value = entry.value?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
  }
  for (final entry in graduate.entries) {
    if (entry.key.trim().toLowerCase() == 'email') {
      final value = entry.value?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
  }
  return '';
}

bool _hasEmail(Map<String, dynamic> graduate) =>
    graduateEmailAddress(graduate).isNotEmpty;

String graduateFullName(Map<String, dynamic> graduate) => [
  graduate['nombres'],
  graduate['apellidopaterno'],
  graduate['apellidomaterno'],
].where((part) => part != null && part.toString().trim().isNotEmpty).join(' ');

String graduateInitials(Map<String, dynamic> graduate) {
  final names = graduateFullName(graduate)
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .take(2);
  final initials = names.map((part) => part[0].toUpperCase()).join();
  return initials.isEmpty ? 'EG' : initials;
}

String graduatePromotionYear(Map<String, dynamic> graduate) {
  final graduationDate = graduate['fechaegreso']?.toString() ?? '';
  if (graduationDate.length >= 4 &&
      int.tryParse(graduationDate.substring(0, 4)) != null) {
    return graduationDate.substring(0, 4);
  }
  return graduate['anioingreso']?.toString().trim() ?? '';
}

int _compareMessages(Map<String, dynamic> a, Map<String, dynamic> b) =>
    _messageDate(a['fecha']).compareTo(_messageDate(b['fecha']));

DateTime _messageDate(Object? value) =>
    DateTime.tryParse(value?.toString() ?? '') ??
    DateTime.fromMillisecondsSinceEpoch(0);

String _formatMessageDate(Object? value) {
  final date = _messageDate(value);
  if (date.millisecondsSinceEpoch == 0) return value?.toString() ?? '';
  final local = date.toLocal();
  final datePart =
      '${local.year.toString().padLeft(4, '0')}-'
      '${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')}';
  final timePart =
      '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
  return '$datePart $timePart';
}

String _messageError(Object error) => switch (error) {
  MessagingServiceException(:final message) => message,
  _ => error.toString(),
};
