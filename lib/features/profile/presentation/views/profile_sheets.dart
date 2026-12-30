import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/connectivity_service.dart';
import '../../../../core/widgets/offline_guard.dart';
import '../../data/dtos/profile_dtos.dart';
import '../../domain/models/player_profile.dart';
import '../view_models/profile_view_model.dart';

Future<void> showEditProfileSheet(BuildContext context, PlayerProfile profile) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _EditProfileSheet(profile: profile),
  );
}

Future<void> showDeactivateProfileSheet(
  BuildContext context, {
  required VoidCallback onDeactivated,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _DeactivateProfileSheet(onDeactivated: onDeactivated),
  );
}

class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet({required this.profile});

  final PlayerProfile profile;

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _firstName = TextEditingController(text: widget.profile.firstName);
  late final _secondName = TextEditingController(text: widget.profile.secondName ?? '');
  late final _firstLastname = TextEditingController(text: widget.profile.firstLastname);
  late final _secondLastname =
      TextEditingController(text: widget.profile.secondLastname ?? '');
  late String _sex = widget.profile.sex.isNotEmpty ? widget.profile.sex : 'M';

  @override
  void dispose() {
    _firstName.dispose();
    _secondName.dispose();
    _firstLastname.dispose();
    _secondLastname.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final vm = context.read<ProfileViewModel>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final ok = await vm.updateProfile(
      UpdateMyProfileRequestDto(
        firstName: _firstName.text,
        secondName: _secondName.text,
        firstLastname: _firstLastname.text,
        secondLastname: _secondLastname.text,
        sex: _sex,
      ),
    );
    if (ok && mounted) {
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Perfil actualizado correctamente.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ProfileViewModel>();
    final isOnline = context.watch<ConnectivityService>().isOnline;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Editar perfil deportivo',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 16),
            if (vm.mutationError != null) ...<Widget>[
              Text(
                vm.mutationError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _firstName,
              maxLength: 50,
              decoration: const InputDecoration(
                labelText: 'Primer nombre',
                border: OutlineInputBorder(),
                counterText: '',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Campo obligatorio.' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _secondName,
              maxLength: 50,
              decoration: const InputDecoration(
                labelText: 'Segundo nombre (opcional)',
                border: OutlineInputBorder(),
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _firstLastname,
              maxLength: 50,
              decoration: const InputDecoration(
                labelText: 'Primer apellido',
                border: OutlineInputBorder(),
                counterText: '',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Campo obligatorio.' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _secondLastname,
              maxLength: 50,
              decoration: const InputDecoration(
                labelText: 'Segundo apellido (opcional)',
                border: OutlineInputBorder(),
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _sex == 'F' ? 'F' : 'M',
              decoration: const InputDecoration(
                labelText: 'Sexo',
                border: OutlineInputBorder(),
              ),
              items: const <DropdownMenuItem<String>>[
                DropdownMenuItem(value: 'M', child: Text('Masculino')),
                DropdownMenuItem(value: 'F', child: Text('Femenino')),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => _sex = value);
                }
              },
            ),
            const SizedBox(height: 16),
            OfflineGuard(
              isOnline: isOnline,
              child: ElevatedButton(
                onPressed: vm.isMutating ? null : _submit,
                child: vm.isMutating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Guardar cambios'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeactivateProfileSheet extends StatefulWidget {
  const _DeactivateProfileSheet({required this.onDeactivated});

  final VoidCallback onDeactivated;

  @override
  State<_DeactivateProfileSheet> createState() => _DeactivateProfileSheetState();
}

class _DeactivateProfileSheetState extends State<_DeactivateProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final vm = context.read<ProfileViewModel>();
    final navigator = Navigator.of(context);
    final ok = await vm.deactivateProfile(_passwordController.text);
    if (ok && mounted) {
      navigator.pop();
      widget.onDeactivated();
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ProfileViewModel>();
    final isOnline = context.watch<ConnectivityService>().isOnline;
    final scheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Dar de baja mi perfil',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.error,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'Esta acción desactivará tu ficha deportiva y cerrará tu sesión. '
              'Para confirmar, ingresa tu contraseña actual.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.black54,
                  ),
            ),
            const SizedBox(height: 16),
            if (vm.mutationError != null) ...<Widget>[
              Text(vm.mutationError!, style: TextStyle(color: scheme.error)),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _passwordController,
              obscureText: true,
              maxLength: 72,
              decoration: const InputDecoration(
                labelText: 'Contraseña actual',
                border: OutlineInputBorder(),
                counterText: '',
              ),
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'La contraseña es obligatoria.' : null,
            ),
            const SizedBox(height: 16),
            OfflineGuard(
              isOnline: isOnline,
              child: ElevatedButton(
                onPressed: vm.isMutating ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: scheme.error,
                  foregroundColor: scheme.onError,
                ),
                child: vm.isMutating
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: scheme.onError,
                        ),
                      )
                    : const Text('Confirmar baja'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
