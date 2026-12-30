import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/config/env.dart';
import '../../../../core/network/connectivity_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/offline_guard.dart';
import '../view_models/auth_view_model.dart';

/// Mobile login screen aligned with `front-tamanaco` (`/auth/login`).
/// Uses `{ identifier, password }` matching `LoginDto` in NestJS.
class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final authVm = context.read<AuthViewModel>();
    await authVm.login(
      identifier: _identifierController.text,
      password: _passwordController.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = AppTheme.isDark(context);
    final isOnline = context.watch<ConnectivityService>().isOnline;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: ListenableBuilder(
                listenable: context.read<AuthViewModel>(),
                builder: (context, _) {
                  final authVm = context.read<AuthViewModel>();
                  return Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Center(
                          child: Image.asset(
                            'assets/images/tamanaco_logo.png',
                            width: 132,
                            fit: BoxFit.contain,
                            semanticLabel: 'Logo Tamanaco Asociación Deportiva',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Tamanaco Tennis',
                          textAlign: TextAlign.center,
                          style: textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppTheme.headingColor(context),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Portal del Jugador',
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppTheme.textMuted(context),
                          ),
                        ),
                        const SizedBox(height: 24),
                        if (!Env.isApiConfigured)
                          _InlineAlert(
                            color: isDark
                                ? AppTheme.darkWarningSoft
                                : const Color(0xFFFFF3E0),
                            foreground: isDark
                                ? AppTheme.darkWarning
                                : const Color(0xFF7A4100),
                            icon: Icons.settings_outlined,
                            message:
                                'API_BASE_URL no configurada. Ejecuta con --dart-define=API_BASE_URL=...',
                          ),
                        if (authVm.errorMessage != null) ...<Widget>[
                          _InlineAlert(
                            color: scheme.errorContainer,
                            foreground: scheme.onErrorContainer,
                            icon: Icons.error_outline,
                            message: authVm.errorMessage!,
                          ),
                        ],
                        TextFormField(
                          controller: _identifierController,
                          enabled: !authVm.isBusy,
                          textInputAction: TextInputAction.next,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const <String>[AutofillHints.username],
                          maxLength: 255,
                          decoration: const InputDecoration(
                            labelText: 'Correo o usuario',
                            hintText: 'jugador@ejemplo.com',
                            prefixIcon: Icon(Icons.person_outline),
                            border: OutlineInputBorder(),
                            counterText: '',
                          ),
                          onChanged: (_) => authVm.clearError(),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Ingresa tu correo o usuario.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _passwordController,
                          enabled: !authVm.isBusy,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.done,
                          autofillHints: const <String>[AutofillHints.password],
                          maxLength: 72,
                          decoration: InputDecoration(
                            labelText: 'Contraseña',
                            prefixIcon: const Icon(Icons.lock_outline),
                            border: const OutlineInputBorder(),
                            counterText: '',
                            suffixIcon: IconButton(
                              tooltip: _obscurePassword
                                  ? 'Mostrar contraseña'
                                  : 'Ocultar contraseña',
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () {
                                setState(() {
                                  _obscurePassword = !_obscurePassword;
                                });
                              },
                            ),
                          ),
                          onChanged: (_) => authVm.clearError(),
                          onFieldSubmitted: (_) {
                            if (isOnline && !authVm.isBusy) {
                              _submit();
                            }
                          },
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Ingresa tu contraseña.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 20),
                        OfflineGuard(
                          isOnline: isOnline,
                          offlineMessage:
                              'Necesitas conexión a internet para iniciar sesión.',
                          child: ElevatedButton(
                            onPressed: authVm.isBusy ? null : _submit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: scheme.primary,
                              foregroundColor: scheme.onPrimary,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: authVm.isBusy
                                ? SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: scheme.onPrimary,
                                    ),
                                  )
                                : const Text('Iniciar sesión'),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InlineAlert extends StatelessWidget {
  const _InlineAlert({
    required this.color,
    required this.foreground,
    required this.icon,
    required this.message,
  });

  final Color color;
  final Color foreground;
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18, color: foreground),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
