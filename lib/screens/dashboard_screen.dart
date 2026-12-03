import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/secretary_registration.dart';
import '../models/registry_entity.dart';
import '../services/app_settings.dart';
import '../services/auth_service.dart';
import '../services/messaging_service.dart';
import '../services/registry_service.dart';
import '../theme/app_colors.dart';
import '../widgets/portal_widgets.dart';
import '../widgets/notifications_sheet.dart';
import 'create_secretary_screen.dart';
import 'dashboard_feature_screens.dart';
import 'graduates_screen.dart';
import 'home_screen.dart';
import 'messaging_screens.dart';
import 'profile_screen.dart';
import 'registry_screens.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.role,
    required this.authService,
    this.responsableId,
    this.registryService,
    this.messagingService,
    this.appSettings,
  });

  final String role;
  final AuthGateway authService;
  final String? responsableId;
  final RegistryGateway? registryService;
  final MessagingGateway? messagingService;
  final AppSettings? appSettings;

  bool get isAdmin {
    final normalizedRole = role.trim().toLowerCase();
    return normalizedRole == 'admin' || normalizedRole == 'administrador';
  }

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static const _notificationTimeout = Duration(seconds: 10);

  int _selectedTab = 0;
  Timer? _notificationsTimer;
  Future<void>? _notificationsRequest;
  bool _isLoadingNotifications = false;
  bool _settingsInitialized = false;
  List<Map<String, dynamic>> _allMessages = [];
  List<Map<String, dynamic>> _notifications = [];
  final Set<String> _readNotificationKeys = {};
  List<Map<String, dynamic>>? _notificationGraduateCache;
  Object? _notificationError;
  late final RegistryGateway _registryService =
      widget.registryService ??
      RegistryService(responsableIdProvider: () => widget.responsableId);
  late final MessagingGateway _messagingService =
      widget.messagingService ?? MessagingService();
  late final AppSettings _appSettings = widget.appSettings ?? AppSettings();

  @override
  void initState() {
    super.initState();
    _appSettings.addListener(_onAppSettingsChanged);
    unawaited(_initializeAccountSettings());
  }

  Future<void> _initializeAccountSettings() async {
    final accountId = widget.responsableId?.trim();
    if (accountId != null && accountId.isNotEmpty) {
      try {
        await _appSettings.load(accountId: accountId);
      } catch (_) {
        // The profile screen displays the preference loading error.
      }
    }
    try {
      await _loadReadNotificationKeys();
    } catch (error) {
      if (mounted) setState(() => _notificationError = error);
    }
    if (!mounted) return;
    setState(() {
      _settingsInitialized = true;
      _selectedTab = switch (_appSettings.startScreen) {
        'Egresados' => 1,
        'Registros' => 2,
        _ => 0,
      };
    });
    _configureNotificationsTimer();
    if (_appSettings.notifyReceivedEmails ||
        _appSettings.notifyPendingFollowUps) {
      unawaited(_loadNotifications());
    }
  }

  @override
  void dispose() {
    _notificationsTimer?.cancel();
    _appSettings.removeListener(_onAppSettingsChanged);
    super.dispose();
  }

  void _onAppSettingsChanged() {
    if (!mounted) return;
    setState(() {});
    if (!_settingsInitialized) return;
    _configureNotificationsTimer();
    if (!_appSettings.notifyReceivedEmails) {
      setState(() {
        _allMessages = [];
      });
    }
    if (!_appSettings.notifyReceivedEmails &&
        !_appSettings.notifyPendingFollowUps) {
      setState(() {
        _notifications = [];
      });
    } else {
      unawaited(_loadNotifications());
    }
  }

  bool _hasPendingFollowUp(Map<String, dynamic> graduate) {
    final status = graduate['estadoseguimiento']
        ?.toString()
        .trim()
        .toLowerCase();
    return status != null &&
        (status.startsWith('pendiente') || status.startsWith('pending'));
  }

  Map<String, dynamic> _toFollowUpNotification(Map<String, dynamic> graduate) =>
      {
        ...graduate,
        '_notificationType': 'seguimiento',
        'idcomunicacion': 'SEGU-${graduate['idegresado'] ?? ''}',
        'asunto': 'Seguimiento pendiente',
        'mensaje': graduate['estadoseguimiento']?.toString() ?? 'Pendiente',
        'fecha': graduate['fechaseguimiento'] ?? graduate['fechaegreso'] ?? '',
      };

  void _configureNotificationsTimer() {
    _notificationsTimer?.cancel();
    _notificationsTimer = null;
    if ((!_appSettings.notifyReceivedEmails &&
            !_appSettings.notifyPendingFollowUps) ||
        _appSettings.notificationFrequency == 'Manual') {
      return;
    }
    final interval = _appSettings.notificationFrequency == 'Cada 1 min'
        ? const Duration(minutes: 1)
        : const Duration(seconds: 30);
    _notificationsTimer = Timer.periodic(interval, (_) {
      if (mounted && !_isLoadingNotifications) {
        unawaited(_loadNotifications());
      }
    });
  }

  Future<void> _loadNotifications() {
    if (!mounted ||
        (!_appSettings.notifyReceivedEmails &&
            !_appSettings.notifyPendingFollowUps)) {
      return Future<void>.value();
    }
    final activeRequest = _notificationsRequest;
    if (activeRequest != null) return activeRequest;

    final request = _performNotificationsLoad();
    _notificationsRequest = request;
    return request.whenComplete(() {
      if (identical(_notificationsRequest, request)) {
        _notificationsRequest = null;
      }
    });
  }

  Future<void> _performNotificationsLoad() async {
    setState(() {
      _isLoadingNotifications = true;
      _notificationError = null;
    });
    try {
      final results = await Future.wait<Object>([
        _appSettings.notifyReceivedEmails
            ? _messagingService.listMessages().timeout(_notificationTimeout)
            : Future.value(<Map<String, dynamic>>[]),
        _appSettings.notifyPendingFollowUps
            ? _registryService
                  .listRecords('egresado')
                  .timeout(_notificationTimeout)
            : Future.value(<Map<String, dynamic>>[]),
      ]);
      final messages = results[0] as List<Map<String, dynamic>>;
      final graduates = results[1] as List<Map<String, dynamic>>;
      if (!mounted) return;
      final incoming = messages.where(_isNotification).toList()
        ..sort(_compareNotifications);
      final followUps =
          graduates
              .where(_hasPendingFollowUp)
              .map(_toFollowUpNotification)
              .toList()
            ..sort(_compareNotifications);
      setState(() {
        _allMessages = messages;
        _notificationGraduateCache = graduates;
        _notifications = [...incoming, ...followUps]
          ..sort(_compareNotifications);
      });
    } catch (error) {
      if (mounted) setState(() => _notificationError = error);
    } finally {
      if (mounted) setState(() => _isLoadingNotifications = false);
    }
  }

  bool _isNotification(Map<String, dynamic> message) {
    const directionFields = ['tipo', 'direccion', 'direction', 'remitente'];
    final received = directionFields.any((field) {
      final value = message[field]?.toString().trim().toLowerCase();
      return value == 'recibido' ||
          value == 'received' ||
          value == 'inbound' ||
          value == 'incoming';
    });
    return received || _hasExplicitUnreadStatus(message);
  }

  bool _hasExplicitUnreadStatus(Map<String, dynamic> message) {
    const readFields = ['leido', 'leída', 'leida', 'visto', 'read', 'seen'];
    for (final field in readFields) {
      if (!message.containsKey(field)) continue;
      final value = message[field];
      if (value == false || value == 0) return true;
      final normalized = value?.toString().trim().toLowerCase();
      if (normalized == 'false' ||
          normalized == 'no' ||
          normalized == '0' ||
          normalized == 'unread' ||
          normalized == 'no leído' ||
          normalized == 'no leido') {
        return true;
      }
    }
    return false;
  }

  bool _isRead(Map<String, dynamic> message) =>
      _readNotificationKeys.contains(_notificationKey(message));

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

  String? get _readNotificationStorageKey {
    final accountId = widget.responsableId?.trim();
    if (accountId == null || accountId.isEmpty) return null;
    return 'notif_vistos_$accountId';
  }

  Future<void> _loadReadNotificationKeys() async {
    final storageKey = _readNotificationStorageKey;
    if (storageKey == null) return;
    final preferences = await SharedPreferences.getInstance();
    final savedKeys = preferences.getStringList(storageKey) ?? const [];
    if (!mounted) return;
    _readNotificationKeys
      ..clear()
      ..addAll(savedKeys);
  }

  Future<void> _markNotificationAsRead(
    Map<String, dynamic> notification,
  ) async {
    final notificationKey = _notificationKey(notification);
    if (!_readNotificationKeys.add(notificationKey)) return;
    if (mounted) setState(() {});

    final storageKey = _readNotificationStorageKey;
    if (storageKey == null) return;
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setStringList(
        storageKey,
        _readNotificationKeys.toList(),
      );
      if (!saved) {
        throw StateError('No se pudo guardar el aviso como leído.');
      }
    } catch (error) {
      if (mounted) {
        _showMessage('No se pudo guardar el estado del aviso: $error');
      }
    }
  }

  int get _unreadNotificationCount =>
      _notifications.where((message) => !_isRead(message)).length;

  int _compareNotifications(
    Map<String, dynamic> first,
    Map<String, dynamic> second,
  ) =>
      _notificationDate(second['fecha'])
          .compareTo(_notificationDate(first['fecha']));

  DateTime _notificationDate(Object? value) =>
      DateTime.tryParse(value?.toString() ?? '') ??
      DateTime.fromMillisecondsSinceEpoch(0);

  Future<void> _showNotifications() async {
    final unreadNotifications = _notifications
        .where((notification) => !_isRead(notification))
        .toList();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => NotificationsSheet(
        messages: unreadNotifications,
        readKeys: _readNotificationKeys,
        registryService: _registryService,
        cachedGraduates: _notificationGraduateCache,
        error: _notificationError,
        onRefresh: _refreshNotificationsFromSheet,
        onOpen: _openNotificationChat,
      ),
    );
  }

  Future<List<Map<String, dynamic>>> _refreshNotificationsFromSheet() async {
    await _loadNotifications();
    final error = _notificationError;
    if (error != null) throw error;
    return _notifications
        .where((notification) => !_isRead(notification))
        .toList();
  }

  Future<void> _openNotificationChat(Map<String, dynamic> notification) async {
    final graduateId = notification['idegresado']?.toString().trim() ?? '';
    if (graduateId.isEmpty) {
      _showMessage('La notificación no contiene el ID del egresado.');
      return;
    }

    try {
      final hasGraduate =
          _notificationGraduateCache?.any(
            (record) => record['idegresado']?.toString().trim() == graduateId,
          ) ??
          false;
      if (!hasGraduate) {
        _notificationGraduateCache = await _registryService
            .listRecords('egresado')
            .timeout(_notificationTimeout);
      }
    } catch (error) {
      if (mounted) {
        _showMessage('No se pudo cargar el perfil del egresado: $error');
      }
      return;
    }
    if (!mounted) return;
    Map<String, dynamic>? graduate;
    for (final record in _notificationGraduateCache!) {
      if (record['idegresado']?.toString().trim() == graduateId) {
        graduate = record;
        break;
      }
    }
    if (graduate == null) {
      _showMessage('No se encontró el egresado $graduateId.');
      return;
    }

    await _markNotificationAsRead(notification);
    if (!mounted) return;
    if (notification['_notificationType'] == 'seguimiento') {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => RegistryDetailScreen(
            entity: registryEntityByName('egresado'),
            record: graduate!,
            registryService: _registryService,
            isAdmin: widget.isAdmin,
            dateFormat: _appSettings.dateFormat,
            onChanged: () {},
          ),
        ),
      );
      if (mounted) await _loadNotifications();
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MessagingChatScreen(
          graduate: graduate!,
          initialMessages: _allMessages
              .where(
                (message) =>
                    message['idegresado']?.toString().trim() == graduateId,
              )
              .toList(),
          messagingService: _messagingService,
          graduates: _notificationGraduateCache!,
          programs: const [],
        ),
      ),
    );
    if (mounted) await _loadNotifications();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _logout() async {
    await widget.authService.signOut();
  }

  Future<void> _createSecretary(SecretaryRegistration registration) {
    if (!widget.isAdmin) {
      throw const AuthServiceException(
        'Solo un administrador puede añadir usuarios.',
      );
    }
    return widget.authService.createSecretary(registration);
  }

  void _openAddUser() {
    if (!widget.isAdmin) {
      _showMessage('Solo un administrador puede añadir usuarios.');
      return;
    }
    setState(() => _selectedTab = 3);
  }

  Future<void> _openDirectory() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => RegistryOverviewScreen(
          title: 'Directorio de egresados',
          entities: const ['egresado', 'programasestudio'],
          role: widget.role,
          responsableId: widget.responsableId ?? '',
          registryService: _registryService,
          visibleRecordCount: _appSettings.visibleRecordCount,
          dateFormat: _appSettings.dateFormat,
        ),
      ),
    );
  }

  Future<void> _openCommunications() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CommunicationsRouteScreen(
          role: widget.role,
          responsableId: widget.responsableId ?? '',
          registryService: _registryService,
          messagingService: _messagingService,
        ),
      ),
    );
  }

  Future<void> _openPersonalWork() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => RegistryOverviewScreen(
          title: 'Datos personales y laborales',
          entities: const ['egresado', 'seguimientos'],
          role: widget.role,
          responsableId: widget.responsableId ?? '',
          registryService: _registryService,
          visibleRecordCount: _appSettings.visibleRecordCount,
          dateFormat: _appSettings.dateFormat,
        ),
      ),
    );
  }

  Future<void> _openJobs() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => RegistryOverviewScreen(
          title: 'Bolsa de trabajo',
          entities: const ['empresas', 'practicas', 'modulospractica'],
          role: widget.role,
          responsableId: widget.responsableId ?? '',
          registryService: _registryService,
          visibleRecordCount: _appSettings.visibleRecordCount,
          dateFormat: _appSettings.dateFormat,
        ),
      ),
    );
  }

  void _openGraduateRegistry() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RegistryListScreen(
          entity: registryEntityByName('egresado'),
          registryService: _registryService,
          isAdmin: widget.isAdmin,
          visibleRecordCount: _appSettings.visibleRecordCount,
          dateFormat: _appSettings.dateFormat,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final destinations = widget.isAdmin
        ? const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              label: 'Inicio',
            ),
            NavigationDestination(
              icon: Icon(Icons.mark_email_unread_outlined),
              label: 'Egresados',
            ),
            NavigationDestination(
              icon: Icon(Icons.folder_open_outlined),
              label: 'Registros',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_add_alt_1_outlined),
              label: 'Crear',
              tooltip: 'Crear nuevo usuario',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              label: 'Más',
            ),
          ]
        : const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              label: 'Inicio',
            ),
            NavigationDestination(
              icon: Icon(Icons.mark_email_unread_outlined),
              label: 'Egresados',
            ),
            NavigationDestination(
              icon: Icon(Icons.folder_open_outlined),
              label: 'Registros',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              label: 'Perfil',
            ),
          ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        titleSpacing: 16,
        title: const InstitutionWordmark(),
        actions: [
          Badge(
            key: const Key('notificationsBadge'),
            isLabelVisible:
                _appSettings.showNotificationBadge &&
                _unreadNotificationCount > 0,
            backgroundColor: Colors.red,
            label: Text(
              _unreadNotificationCount > 99
                  ? '99+'
                  : _unreadNotificationCount.toString(),
            ),
            child: IconButton(
              key: const Key('notificationsButton'),
              tooltip: 'Notificaciones',
              onPressed: _settingsInitialized ? _showNotifications : null,
              icon: const Icon(Icons.notifications_outlined, color: appNavy),
            ),
          ),
          IconButton(
            key: const Key('logoutButton'),
            tooltip: 'Cerrar sesión',
            onPressed: () async {
              await _logout();
            },
            icon: const Icon(Icons.logout_rounded, color: appNavy),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: IndexedStack(
              index: _selectedTab,
              children: widget.isAdmin
                  ? [
                      HomeScreen(
                        registryService: _registryService,
                        messagingService: _messagingService,
                        onOpenDirectory: _openDirectory,
                        onOpenCommunications: _openCommunications,
                        onOpenPersonalWork: _openPersonalWork,
                        onOpenJobs: _openJobs,
                      ),
                      GraduatesScreen(
                        registryService: _registryService,
                        messagingService: _messagingService,
                        onAddGraduate: _openGraduateRegistry,
                      ),
                      RegistryHubScreen(
                        registryService: _registryService,
                        isAdmin: true,
                        visibleRecordCount: _appSettings.visibleRecordCount,
                        dateFormat: _appSettings.dateFormat,
                      ),
                      CreateSecretaryScreen(onCreate: _createSecretary),
                      ProfileScreen(
                        isAdmin: true,
                        role: widget.role,
                        responsableId: widget.responsableId ?? '',
                        authService: widget.authService,
                        registryService: _registryService,
                        appSettings: _appSettings,
                        onLogout: _logout,
                        onManageUsers: _openAddUser,
                        onMessage: _showMessage,
                      ),
                    ]
                  : [
                      HomeScreen(
                        registryService: _registryService,
                        messagingService: _messagingService,
                        onOpenDirectory: _openDirectory,
                        onOpenCommunications: _openCommunications,
                        onOpenPersonalWork: _openPersonalWork,
                        onOpenJobs: _openJobs,
                      ),
                      GraduatesScreen(
                        registryService: _registryService,
                        messagingService: _messagingService,
                        onAddGraduate: _openGraduateRegistry,
                      ),
                      RegistryHubScreen(
                        registryService: _registryService,
                        isAdmin: false,
                        visibleRecordCount: _appSettings.visibleRecordCount,
                        dateFormat: _appSettings.dateFormat,
                      ),
                      ProfileScreen(
                        isAdmin: false,
                        role: widget.role,
                        responsableId: widget.responsableId ?? '',
                        authService: widget.authService,
                        registryService: _registryService,
                        appSettings: _appSettings,
                        onLogout: _logout,
                        onManageUsers: _openAddUser,
                        onMessage: _showMessage,
                      ),
                    ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTab,
        onDestinationSelected: (index) {
          if (!_settingsInitialized) return;
          if (widget.isAdmin && index == 3) {
            _openAddUser();
            return;
          }
          setState(() => _selectedTab = index);
        },
        destinations: destinations,
      ),
    );
  }
}
