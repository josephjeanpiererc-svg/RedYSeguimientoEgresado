import 'package:flutter/material.dart';

import '../models/secretary_registration.dart';
import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import '../widgets/portal_widgets.dart';

class CreateSecretaryScreen extends StatefulWidget {
  const CreateSecretaryScreen({super.key, required this.onCreate});

  final Future<void> Function(SecretaryRegistration registration) onCreate;

  @override
  State<CreateSecretaryScreen> createState() => _CreateSecretaryScreenState();
}

class _CreateSecretaryScreenState extends State<CreateSecretaryScreen> {
  static const _areasPertenecientes = [
    'Dirección General',
    'Secretaría Académica',
    'Administración y Finanzas',
    'Oficina de Sistemas / Soporte TI',
    'Mesa de Partes / Admisión',
    'Bienestar Estudiantil / Biblioteca',
  ];

  final _formKey = GlobalKey<FormState>();
  final _dniController = TextEditingController();
  final _namesController = TextEditingController();
  final _paternalSurnameController = TextEditingController();
  final _maternalSurnameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _selectedArea;
  String? _verificationEmail;

  @override
  void dispose() {
    _dniController.dispose();
    _namesController.dispose();
    _paternalSurnameController.dispose();
    _maternalSurnameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final area = _selectedArea;
    if (area == null) return;

    setState(() => _isSubmitting = true);
    try {
      final email = _emailController.text.trim();
      await widget.onCreate(
        SecretaryRegistration(
          idsecretaria: 'secre${_dniController.text.trim()}',
          dni: _dniController.text.trim(),
          nombres: _namesController.text.trim(),
          apellidopaterno: _paternalSurnameController.text.trim(),
          apellidomaterno: _maternalSurnameController.text.trim(),
          telefono: _phoneController.text.trim(),
          correo: _emailController.text.trim(),
          usuario: _usernameController.text.trim().toLowerCase(),
          contrasena: _passwordController.text,
          areaperteneciente: area,
        ),
      );
      if (!mounted) return;
      _clearForm();
      setState(() => _verificationEmail = email);
    } on AuthServiceException catch (error) {
      _showError(error.message);
    } on StateError catch (error) {
      _showError(error.message.toString());
    } on FormatException catch (error) {
      _showError('Respuesta inválida del servicio: ${error.message}');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _clearForm() {
    _formKey.currentState?.reset();
    _dniController.clear();
    _namesController.clear();
    _paternalSurnameController.clear();
    _maternalSurnameController.clear();
    _phoneController.clear();
    _emailController.clear();
    _usernameController.clear();
    _passwordController.clear();
    setState(() {
      _selectedArea = null;
      _obscurePassword = true;
    });
  }

  void _startAnotherRegistration() {
    setState(() => _verificationEmail = null);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final verificationEmail = _verificationEmail;
    if (verificationEmail != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.mark_email_read_outlined,
                  size: 72,
                  color: appBlue,
                ),
                const SizedBox(height: 20),
                Text(
                  'Revisa tu correo',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Hemos enviado un enlace a tu correo para verificar la cuenta.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 15,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                SelectableText(
                  verificationEmail,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Revisa también la carpeta de correo no deseado.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  key: const Key('registerAnotherSecretaryButton'),
                  onPressed: _startAnotherRegistration,
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Registrar otra secretaría'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const InstitutionHero(),
          const SizedBox(height: 8),
          Text(
            'Añadir un Usuario Nuevo',
            style: TextStyle(
              color: colors.primary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Crear Usuario:',
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 25,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'El trabajo y la salud de nuestro Alumno:',
            style: TextStyle(color: colors.onSurfaceVariant, fontSize: 14),
          ),
          const SizedBox(height: 12),
          Text(
            'Datos Personales:',
            style: TextStyle(
              color: colors.onSurface,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _FormSection(
                  children: [
                    _buildField('Dni:', _dniController, required: true),
                    _buildField('Nombres:', _namesController, required: true),
                    _buildField(
                      'Apellido Paterno:',
                      _paternalSurnameController,
                      required: true,
                    ),
                    _buildField(
                      'Apellido Materno:',
                      _maternalSurnameController,
                      required: true,
                    ),
                    _buildField(
                      'Telefono:',
                      _phoneController,
                      keyboardType: TextInputType.phone,
                      required: true,
                    ),
                    _buildField(
                      'Correo:',
                      _emailController,
                      keyboardType: TextInputType.emailAddress,
                      required: true,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Este campo es obligatorio';
                        }
                        if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                            .hasMatch(value.trim())) {
                          return 'Ingresa un correo válido';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Usuario y Contraseña:',
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 7),
                _FormSection(
                  children: [
                    _buildField(
                      'Usuarios:',
                      _usernameController,
                      required: true,
                    ),
                    _buildField(
                      'Contraseña:',
                      _passwordController,
                      required: true,
                      obscureText: _obscurePassword,
                      suffixIcon: IconButton(
                        tooltip: _obscurePassword
                            ? 'Mostrar contraseña'
                            : 'Ocultar contraseña',
                        onPressed: () {
                          setState(() {
                            _obscurePassword = !_obscurePassword;
                          });
                        },
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 18,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'La contraseña es obligatoria';
                        }
                        if (value.length < 6) {
                          return 'Usa al menos 6 caracteres';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Datos Institucionales o Trabajo:',
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 7),
                _FormSection(children: [_buildAreaDropdown()]),
                const SizedBox(height: 18),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    key: const Key('createSecretaryButton'),
                    onPressed: _isSubmitting ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: appBlue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Crear Usuario'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: Text(
              'Contactos ficticios para mostrar el diseño.',
              style: TextStyle(color: colors.onSurfaceVariant, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAreaDropdown() {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Area Perteneciente:',
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          DropdownButtonFormField<String>(
            key: const Key('secretaryAreaDropdown'),
            initialValue: null,
            isExpanded: true,
            menuMaxHeight: 320,
            style: TextStyle(color: colors.onSurface),
            decoration: InputDecoration(
              filled: true,
              fillColor: colors.surfaceContainerHighest,
              hintStyle: TextStyle(color: colors.onSurfaceVariant),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              errorStyle: const TextStyle(fontSize: 10),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: BorderSide(color: colors.primary, width: 1.3),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: const BorderSide(color: Color(0xFFB3261E)),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: const BorderSide(
                  color: Color(0xFFB3261E),
                  width: 1.3,
                ),
              ),
            ),
            hint: const Text('Selecciona un área'),
            items: _areasPertenecientes
                .map(
                  (area) => DropdownMenuItem<String>(
                    value: area,
                    child: Text(area, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: _isSubmitting
                ? null
                : (area) => setState(() => _selectedArea = area),
            validator: (area) => area == null ? 'Selecciona un área' : null,
          ),
        ],
      ),
    );
  }

  Widget _buildField(
    String label,
    TextEditingController controller, {
    bool required = false,
    bool obscureText = false,
    TextInputType? keyboardType,
    Widget? suffixIcon,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: TextStyle(
              color: colors.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          TextFormField(
            controller: controller,
            style: TextStyle(color: colors.onSurface),
            keyboardType: keyboardType,
            obscureText: obscureText,
            maxLines: obscureText ? 1 : maxLines,
            decoration: InputDecoration(
              suffixIcon: suffixIcon,
              filled: true,
              fillColor: colors.surfaceContainerHighest,
              hintStyle: TextStyle(color: colors.onSurfaceVariant),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              errorStyle: const TextStyle(fontSize: 10),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: BorderSide(color: colors.primary, width: 1.3),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: const BorderSide(color: Color(0xFFB3261E)),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: const BorderSide(
                  color: Color(0xFFB3261E),
                  width: 1.3,
                ),
              ),
            ),
            validator:
                validator ??
                (value) => required && (value == null || value.trim().isEmpty)
                    ? 'Este campo es obligatorio'
                    : null,
          ),
        ],
      ),
    );
  }
}

class _FormSection extends StatelessWidget {
  const _FormSection({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 5),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}
