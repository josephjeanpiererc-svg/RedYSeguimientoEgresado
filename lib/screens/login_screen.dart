import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import '../widgets/portal_widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.authService});

  final AuthGateway authService;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  bool _isAdminLogin = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    try {
      await widget.authService.signIn(
        _usernameController.text.trim(),
        _passwordController.text,
      );
    } on AuthServiceException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    } on StateError catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    } on FormatException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Respuesta inválida del servicio: $error')),
        );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Container(height: 7, color: appBlue),
          Expanded(
            child: SafeArea(
              top: false,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 430),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 20,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const InstitutionHeader(),
                                const SizedBox(height: 40),
                                Text(
                                  'Seguimiento de\negresados',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(
                                        color: appNavy,
                                        fontSize: 24,
                                        fontWeight: FontWeight.w700,
                                        height: 1.2,
                                      ),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Seguimos conectados contigo.',
                                  style: TextStyle(
                                    color: appMuted,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                _buildLoginCard(),
                                const SizedBox(height: 30),
                                const ContactFooter(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginCard() {
    const title = 'Iniciar sesión';
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFDCE6F4)),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEBF2FD),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.person_outline_rounded, color: appBlue),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: appNavy,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _isAdminLogin
                            ? 'Acceso de administración'
                            : 'Acceso de Secretaría',
                        style: const TextStyle(color: appMuted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const _FieldLabel('Usuario:'),
            const SizedBox(height: 7),
            TextFormField(
              key: const Key('usernameField'),
              controller: _usernameController,
              keyboardType: TextInputType.text,
              autocorrect: false,
              style: const TextStyle(
                color: appNavy,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              cursorColor: appBlue,
              textInputAction: TextInputAction.next,
              decoration: _inputDecoration('Ingresa tu usuario'),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'El usuario es obligatorio'
                  : null,
            ),
            const SizedBox(height: 14),
            const _FieldLabel('Contraseña'),
            const SizedBox(height: 7),
            TextFormField(
              key: const Key('passwordField'),
              controller: _passwordController,
              obscureText: _obscurePassword,
              style: const TextStyle(
                color: appNavy,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              cursorColor: appBlue,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _signIn(),
              decoration: _inputDecoration(
                'Ingresa tu contraseña',
                suffixIcon: IconButton(
                  tooltip: _obscurePassword
                      ? 'Mostrar contraseña'
                      : 'Ocultar contraseña',
                  onPressed: () {
                    setState(() => _obscurePassword = !_obscurePassword);
                  },
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 19,
                    color: appMuted,
                  ),
                ),
              ),
              validator: (value) => value == null || value.isEmpty
                  ? 'La contraseña es obligatoria'
                  : null,
            ),
            const SizedBox(height: 25),
            SizedBox(
              height: 47,
              child: FilledButton(
                key: const Key('loginButton'),
                onPressed: _isSubmitting ? null : _signIn,
                style: FilledButton.styleFrom(
                  backgroundColor: appBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(title),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Divider(height: 1, color: Color(0xFFE9EFF7)),
            ),
            Center(
              child: TextButton(
                key: const Key('switchLoginMode'),
                onPressed: _isSubmitting
                    ? null
                    : () {
                        setState(() {
                          _isAdminLogin = !_isAdminLogin;
                          _formKey.currentState?.reset();
                          _usernameController.clear();
                          _passwordController.clear();
                        });
                      },
                style: TextButton.styleFrom(
                  foregroundColor: appBlue,
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 20),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: Text(
                  _isAdminLogin
                      ? 'Volver al acceso de Secretaría'
                      : 'Ingresar como administrador',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint, {Widget? suffixIcon}) {
    const borderColor = Color(0xFFD1DDF0);
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: const Color(0xFFFCFDFF),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      errorStyle: const TextStyle(fontSize: 11),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: const BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: const BorderSide(color: appBlue, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: const BorderSide(color: Color(0xFFB3261E)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: const BorderSide(color: Color(0xFFB3261E), width: 1.4),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        color: Color(0xFF344C6D),
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}
