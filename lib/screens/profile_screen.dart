import 'package:flutter/material.dart';

import '../services/app_settings.dart';
import '../services/auth_service.dart';
import '../services/registry_service.dart';
import '../theme/app_colors.dart';
import '../widgets/portal_widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.isAdmin,
    required this.role,
    required this.responsableId,
    required this.authService,
    required this.registryService,
    required this.appSettings,
    required this.onLogout,
    required this.onManageUsers,
    required this.onMessage,
  });

  final bool isAdmin;
  final String role;
  final String responsableId;
  final AuthGateway authService;
  final RegistryGateway registryService;
  final AppSettings appSettings;
  final Future<void> Function() onLogout;
  final VoidCallback onManageUsers;
  final ValueChanged<String> onMessage;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _requestTimeout = Duration(seconds: 12);
  late Future<Map<String, dynamic>> _profileFuture;
  Map<String, dynamic>? _profile;
  Object? _profileError;
  bool _isSavingProfile = false;
  bool _isChangingPassword = false;

  String get _role => widget.isAdmin ? 'admin' : 'secretaria';
  String get _roleLabel => widget.isAdmin ? 'Administrador' : 'Secretaría';

  @override
  void initState() {
    super.initState();
    _profileFuture = _loadProfile();
  }

  Future<Map<String, dynamic>> _loadProfile() async {
    try {
      final profile = await widget.registryService
          .getResponsibleProfile(widget.responsableId, _role)
          .timeout(_requestTimeout);
      if (mounted) {
        setState(() {
          _profile = profile;
          _profileError = null;
        });
      }
      return profile;
    } catch (error) {
      if (mounted) setState(() => _profileError = error);
      rethrow;
    }
  }

  Future<void> _reloadProfile() async {
    if (!mounted) return;
    setState(() {
      _profileError = null;
      _profileFuture = _loadProfile();
    });
    try {
      await _profileFuture;
    } catch (_) {
      // The error is rendered by the profile panel.
    }
  }

  String get _displayName {
    final profile = _profile;
    if (profile == null) return _roleLabel;
    final names =
        [
              profile['nombres'],
              profile['apellidopaterno'],
              profile['apellidomaterno'],
            ]
            .map((value) => value?.toString().trim() ?? '')
            .where((value) => value.isNotEmpty)
            .toList();
    return names.isEmpty ? _roleLabel : names.join(' ');
  }

  String get _email => _profile?['correo']?.toString().trim().isNotEmpty == true
      ? _profile!['correo'].toString().trim()
      : 'Correo institucional no registrado';

  String get _phone =>
      _profile?['telefono']?.toString().trim().isNotEmpty == true
      ? _profile!['telefono'].toString().trim()
      : 'Teléfono no registrado';

  String get _initials {
    final parts = _displayName
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return widget.isAdmin ? 'AD' : 'SE';
    return parts.take(2).map((part) => part[0].toUpperCase()).join();
  }

  Future<void> _editProfile() async {
    final profile = _profile ?? const <String, dynamic>{};
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => _ProfileEditDialog(profile: profile),
    );
    if (result != null && mounted) {
      await _saveProfile(result);
    }
  }

  Future<void> _saveProfile(Map<String, String> values) async {
    setState(() => _isSavingProfile = true);
    final oldEmail = _profile?['correo']?.toString().trim() ?? '';
    final newEmail = values['correo']!.trim();
    final currentPassword = values['_currentPassword'] ?? '';
    final emailChanged = newEmail.toLowerCase() != oldEmail.toLowerCase();
    try {
      if (emailChanged) {
        final emailUpdated = await widget.authService
            .updateEmail(currentPassword: currentPassword, newEmail: newEmail)
            .timeout(_requestTimeout);
        if (!emailUpdated) {
          if (mounted) {
            _showMessage(
              'Te enviamos un enlace para confirmar el nuevo correo. '
              'Después de verificarlo, vuelve a guardar el perfil.',
            );
          }
          return;
        }
      }
      final updated = await widget.registryService
          .updateResponsibleProfile(widget.responsableId, _role, {
            'nombres': values['nombres']!,
            'apellidopaterno': values['apellidopaterno']!,
            'apellidomaterno': values['apellidomaterno']!,
            'correo': newEmail,
            'telefono': values['telefono']!,
          })
          .timeout(_requestTimeout);
      if (!mounted) return;
      setState(() {
        _profile = {...?_profile, ...updated};
        _profileFuture = Future.value(_profile!);
      });
      _showMessage('Perfil actualizado.');
    } catch (error) {
      if (mounted) _showMessage('No se pudo actualizar el perfil: $error');
    } finally {
      if (mounted) setState(() => _isSavingProfile = false);
    }
  }

  Future<void> _changePassword() async {
    final values = await showDialog<List<String>>(
      context: context,
      builder: (_) => const _ChangePasswordDialog(),
    );
    if (values == null || !mounted) return;
    setState(() => _isChangingPassword = true);
    try {
      await widget.authService
          .changePassword(currentPassword: values[0], newPassword: values[1])
          .timeout(_requestTimeout);
      if (mounted) _showMessage('Contraseña actualizada en Firebase.');
    } catch (error) {
      if (mounted) _showMessage('No se pudo cambiar la contraseña: $error');
    } finally {
      if (mounted) setState(() => _isChangingPassword = false);
    }
  }

  Future<void> _openNotificationsSettings() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _SettingsSheet(
      title: 'Notificaciones',
      description: 'Avisos del sistema y seguimiento',
      children: [
        _PreferenceSwitch(
          title: 'Indicador en la campana',
          value: widget.appSettings.showNotificationBadge,
          onChanged: widget.appSettings.setShowNotificationBadge,
        ),
        _PreferenceSwitch(
          title: 'Correos recibidos',
          value: widget.appSettings.notifyReceivedEmails,
          onChanged: widget.appSettings.setNotifyReceivedEmails,
        ),
        _PreferenceSwitch(
          title: 'Seguimientos pendientes',
          value: widget.appSettings.notifyPendingFollowUps,
          onChanged: widget.appSettings.setNotifyPendingFollowUps,
        ),
        _PreferenceChoice<String>(
          title: 'Frecuencia de revisión',
          value: widget.appSettings.notificationFrequency,
          options: const ['Manual', 'Cada 30 s', 'Cada 1 min'],
          onChanged: widget.appSettings.setNotificationFrequency,
        ),
      ],
    ),
  );

  Future<void> _openAccountSettings() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _SettingsSheet(
      title: 'Preferencias de cuenta',
      description: 'Idioma y opciones de visualización',
      children: [
        _PreferenceChoice<String>(
          title: 'Pantalla inicial',
          value: widget.appSettings.startScreen,
          options: const ['Inicio', 'Egresados', 'Registros'],
          onChanged: widget.appSettings.setStartScreen,
        ),
        _PreferenceChoice<int>(
          title: 'Registros visibles',
          value: widget.appSettings.visibleRecordCount,
          options: const [10, 25, 50],
          labelFor: (value) => '$value',
          onChanged: widget.appSettings.setVisibleRecordCount,
        ),
        _PreferenceChoice<String>(
          title: 'Formato de fecha',
          value: widget.appSettings.dateFormat,
          options: const ['dd/MM/yyyy', 'yyyy-MM-dd'],
          onChanged: widget.appSettings.setDateFormat,
        ),
      ],
    ),
  );

  Future<void> _openAppearanceSettings() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _SettingsSheet(
      title: 'Apariencia',
      description: 'Ajusta el aspecto de la aplicación',
      children: [
        _PreferenceChoice<ThemeMode>(
          title: 'Tema',
          value: widget.appSettings.themeMode,
          options: const [ThemeMode.light, ThemeMode.dark, ThemeMode.system],
          labelFor: (mode) => switch (mode) {
            ThemeMode.light => 'Claro',
            ThemeMode.dark => 'Oscuro',
            ThemeMode.system => 'Sistema',
          },
          onChanged: widget.appSettings.setThemeMode,
        ),
        _PreferenceSwitch(
          title: 'Texto grande',
          value: widget.appSettings.largeText,
          onChanged: widget.appSettings.setLargeText,
        ),
      ],
    ),
  );

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final settingsLoadError = widget.appSettings.loadError;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          const Text(
            'TU CUENTA',
            style: TextStyle(
              color: appBlue,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Perfil',
            style: TextStyle(
              color: appNavy,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Administra tu cuenta y tus preferencias.',
            style: TextStyle(color: appMuted, fontSize: 12),
          ),
          if (settingsLoadError != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'No se pudieron cargar las preferencias guardadas: $settingsLoadError',
                style: const TextStyle(color: Colors.red, fontSize: 12),
              ),
            ),
          const SizedBox(height: 18),
          FutureBuilder<Map<String, dynamic>>(
            future: _profileFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting &&
                  _profile == null) {
                return const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                );
              }
              if (snapshot.hasError && _profile == null) {
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.error_outline, color: Colors.red),
                    title: const Text('No se pudo cargar el perfil'),
                    subtitle: Text('$_profileError'),
                    trailing: IconButton(
                      tooltip: 'Reintentar',
                      onPressed: _reloadProfile,
                      icon: const Icon(Icons.refresh),
                    ),
                  ),
                );
              }
              return InkWell(
                borderRadius: BorderRadius.circular(15),
                onTap: _isSavingProfile ? null : _editProfile,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCE3EA),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: const Color(0xFFD0D8E0)),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: const Color(0xFFF0F4F8),
                        child: Text(
                          _initials,
                          style: const TextStyle(
                            color: appBlue,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _displayName,
                              style: const TextStyle(
                                color: appNavy,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 5),
                            const Text(
                              'IESTP Luciano Castillo Colonna',
                              style: TextStyle(color: appMuted, fontSize: 10),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              _roleLabel,
                              style: const TextStyle(
                                color: appMuted,
                                fontSize: 9,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              [
                                    _profile?['areaperteneciente']
                                        ?.toString()
                                        .trim(),
                                    _email,
                                    _phone,
                                  ]
                                  .where(
                                    (value) =>
                                        value != null && value.isNotEmpty,
                                  )
                                  .join(' · '),
                              style: const TextStyle(
                                color: appMuted,
                                fontSize: 9,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_isSavingProfile)
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else
                        const Icon(Icons.chevron_right, color: appMuted),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 22),
          const SectionHeading(title: 'Ajustes'),
          StaffSettingTile(
            icon: Icons.mail_outline,
            title: 'Notificaciones',
            subtitle: 'Avisos del sistema y seguimiento',
            onTap: _openNotificationsSettings,
          ),
          StaffSettingTile(
            icon: Icons.settings_outlined,
            title: 'Preferencias de cuenta',
            subtitle: 'Idioma y opciones de visualización',
            onTap: _openAccountSettings,
          ),
          StaffSettingTile(
            icon: Icons.security_outlined,
            title: 'Privacidad y seguridad',
            subtitle: 'Contraseña y acceso a tu cuenta',
            onTap: _openPrivacySettings,
          ),
          StaffSettingTile(
            icon: Icons.contrast_outlined,
            title: 'Apariencia',
            subtitle: 'Ajusta el aspecto de la aplicación',
            onTap: _openAppearanceSettings,
          ),
          if (widget.isAdmin)
            StaffSettingTile(
              icon: Icons.manage_accounts_outlined,
              title: 'Gestionar usuarios y roles',
              subtitle: 'Añadir usuarios de Secretaría',
              onTap: widget.onManageUsers,
            ),
          const SizedBox(height: 18),
          const SectionHeading(title: 'Ayuda'),
          StaffSettingTile(
            icon: Icons.help_outline,
            title: 'Ayuda y contacto',
            subtitle: 'Encuentra soporte para usar el sistema',
            onTap: () => widget.onMessage('Soporte institucional.'),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 46,
            child: OutlinedButton(
              onPressed: widget.onLogout,
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF805B5B),
                side: const BorderSide(color: Color(0xFFD0D8E0)),
                backgroundColor: const Color(0xFFDCE3EA),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: const Text('Cerrar sesión'),
            ),
          ),
          const SizedBox(height: 18),
          const Center(
            child: Text(
              'IESTP Luciano Castillo Colonna',
              style: TextStyle(color: appMuted, fontSize: 10),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openPrivacySettings() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _SettingsSheet(
      title: 'Privacidad y seguridad',
      description: 'Contraseña y acceso a tu cuenta',
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('ID de responsable'),
          subtitle: Text(widget.responsableId),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Rol'),
          subtitle: Text(_roleLabel),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Estado de cuenta'),
          subtitle: Text(
            _profile?['estado']?.toString().trim().isNotEmpty == true
                ? _profile!['estado'].toString()
                : 'Activa',
          ),
        ),
        if (_isChangingPassword)
          const Center(child: CircularProgressIndicator())
        else
          FilledButton.icon(
            onPressed: _changePassword,
            icon: const Icon(Icons.password_outlined),
            label: const Text('Cambiar contraseña'),
          ),
        if (widget.isAdmin)
          TextButton.icon(
            onPressed: () {
              Navigator.pop(context);
              widget.onManageUsers();
            },
            icon: const Icon(Icons.manage_accounts_outlined),
            label: const Text('Gestionar usuarios y roles'),
          ),
      ],
    ),
  );
}

class _ProfileEditDialog extends StatefulWidget {
  const _ProfileEditDialog({required this.profile});

  final Map<String, dynamic> profile;

  @override
  State<_ProfileEditDialog> createState() => _ProfileEditDialogState();
}

class _ProfileEditDialogState extends State<_ProfileEditDialog> {
  late final _namesController = TextEditingController(
    text: widget.profile['nombres']?.toString() ?? '',
  );
  late final _paternalSurnameController = TextEditingController(
    text: widget.profile['apellidopaterno']?.toString() ?? '',
  );
  late final _maternalSurnameController = TextEditingController(
    text: widget.profile['apellidomaterno']?.toString() ?? '',
  );
  late final _emailController = TextEditingController(
    text: widget.profile['correo']?.toString() ?? '',
  );
  late final _phoneController = TextEditingController(
    text: widget.profile['telefono']?.toString() ?? '',
  );
  final _passwordController = TextEditingController();

  bool get _emailChanged =>
      _emailController.text.trim() !=
      (widget.profile['correo']?.toString().trim() ?? '');

  @override
  void dispose() {
    _namesController.dispose();
    _paternalSurnameController.dispose();
    _maternalSurnameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _save() {
    final names = _namesController.text.trim();
    final email = _emailController.text.trim();
    if (names.isEmpty ||
        !_isValidEmail(email) ||
        (_emailChanged && _passwordController.text.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Completa el nombre, un correo válido y la contraseña actual si cambiaste el correo.',
          ),
        ),
      );
      return;
    }
    Navigator.pop(context, {
      'nombres': names,
      'apellidopaterno': _paternalSurnameController.text.trim(),
      'apellidomaterno': _maternalSurnameController.text.trim(),
      'correo': email,
      'telefono': _phoneController.text.trim(),
      '_currentPassword': _passwordController.text,
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Mi perfil'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('profileNamesField'),
            controller: _namesController,
            decoration: const InputDecoration(labelText: 'Nombres'),
          ),
          TextField(
            key: const Key('profilePaternalSurnameField'),
            controller: _paternalSurnameController,
            decoration: const InputDecoration(labelText: 'Apellido paterno'),
          ),
          TextField(
            key: const Key('profileMaternalSurnameField'),
            controller: _maternalSurnameController,
            decoration: const InputDecoration(labelText: 'Apellido materno'),
          ),
          TextField(
            key: const Key('profileEmailField'),
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Correo'),
            onChanged: (_) => setState(() {}),
          ),
          TextField(
            key: const Key('profilePhoneField'),
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Teléfono'),
          ),
          if (_emailChanged)
            TextField(
              key: const Key('profileCurrentPasswordField'),
              controller: _passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Contraseña actual para cambiar el correo',
              ),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        key: const Key('saveResponsibleProfileButton'),
        onPressed: _save,
        child: const Text('Guardar'),
      ),
    ],
  );
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmationController = TextEditingController();

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmationController.dispose();
    super.dispose();
  }

  void _submit() {
    final current = _currentController.text;
    final password = _newController.text;
    if (current.isEmpty ||
        password.length < 6 ||
        password != _confirmationController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Verifica la contraseña actual, que la nueva tenga 6 caracteres y que ambas coincidan.',
          ),
        ),
      );
      return;
    }
    Navigator.pop(context, [current, password]);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Cambiar contraseña'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _currentController,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Contraseña actual'),
          ),
          TextField(
            controller: _newController,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Nueva contraseña'),
          ),
          TextField(
            controller: _confirmationController,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Confirmar contraseña',
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Actualizar')),
    ],
  );
}

bool _isValidEmail(String email) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);

class _SettingsSheet extends StatelessWidget {
  const _SettingsSheet({
    required this.title,
    required this.description,
    required this.children,
  });

  final String title;
  final String description;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 5),
        Text(description, style: const TextStyle(color: appMuted)),
        const SizedBox(height: 14),
        ...children,
      ],
    ),
  );
}

class _PreferenceSwitch extends StatefulWidget {
  const _PreferenceSwitch({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final Future<void> Function(bool) onChanged;

  @override
  State<_PreferenceSwitch> createState() => _PreferenceSwitchState();
}

class _PreferenceSwitchState extends State<_PreferenceSwitch> {
  late bool _value = widget.value;

  @override
  void didUpdateWidget(covariant _PreferenceSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) _value = widget.value;
  }

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(widget.title),
    value: _value,
    onChanged: (next) async {
      setState(() => _value = next);
      try {
        await widget.onChanged(next);
      } catch (error) {
        if (mounted) setState(() => _value = widget.value);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('No se guardó la preferencia: $error')),
          );
        }
      }
    },
  );
}

class _PreferenceChoice<T> extends StatefulWidget {
  const _PreferenceChoice({
    required this.title,
    required this.value,
    required this.options,
    required this.onChanged,
    this.labelFor,
  });

  final String title;
  final T value;
  final List<T> options;
  final Future<void> Function(T) onChanged;
  final String Function(T)? labelFor;

  @override
  State<_PreferenceChoice<T>> createState() => _PreferenceChoiceState<T>();
}

class _PreferenceChoiceState<T> extends State<_PreferenceChoice<T>> {
  late T _value = widget.value;

  @override
  void didUpdateWidget(covariant _PreferenceChoice<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) _value = widget.value;
  }

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(widget.title),
    trailing: DropdownButton<T>(
      value: widget.options.contains(_value) ? _value : widget.options.first,
      items: widget.options
          .map(
            (option) => DropdownMenuItem<T>(
              value: option,
              child: Text(widget.labelFor?.call(option) ?? option.toString()),
            ),
          )
          .toList(),
      onChanged: (next) async {
        if (next == null) return;
        setState(() => _value = next);
        try {
          await widget.onChanged(next);
        } catch (error) {
          if (mounted) setState(() => _value = widget.value);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('No se guardó la preferencia: $error')),
            );
          }
        }
      },
    ),
  );
}
