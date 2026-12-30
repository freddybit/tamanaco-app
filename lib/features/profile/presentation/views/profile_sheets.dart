import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/connectivity_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/offline_guard.dart';
import '../../data/dtos/profile_dtos.dart';
import '../../domain/models/player_profile.dart';
import '../view_models/profile_view_model.dart';

Future<void> showEditProfileSheet(
  BuildContext context,
  PlayerProfile profile, {
  List<PlayerPlaceOption> places = const <PlayerPlaceOption>[],
  List<PlayerClubOption> clubs = const <PlayerClubOption>[],
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _EditProfileSheet(
      profile: profile,
      places: places,
      clubs: clubs,
    ),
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
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _DeactivateProfileSheet(onDeactivated: onDeactivated),
  );
}

final class _PhoneControllers {
  _PhoneControllers({
    String areaCode = '+58',
    String operatorCode = '412',
    String phoneNumber = '',
  })  : area = TextEditingController(text: areaCode),
        operator = TextEditingController(text: operatorCode),
        number = TextEditingController(text: phoneNumber);

  final TextEditingController area;
  final TextEditingController operator;
  final TextEditingController number;

  void dispose() {
    area.dispose();
    operator.dispose();
    number.dispose();
  }
}

class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet({
    required this.profile,
    required this.places,
    required this.clubs,
  });

  final PlayerProfile profile;
  final List<PlayerPlaceOption> places;
  final List<PlayerClubOption> clubs;

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _firstName = TextEditingController(text: widget.profile.firstName);
  late final _secondName =
      TextEditingController(text: widget.profile.secondName ?? '');
  late final _firstLastname =
      TextEditingController(text: widget.profile.firstLastname);
  late final _secondLastname =
      TextEditingController(text: widget.profile.secondLastname ?? '');
  late final _docNumber = TextEditingController(
    text: widget.profile.identityDocument?.docNumber ?? '',
  );

  late String _sex = _normalizeSex(widget.profile.sex);
  late String _docType =
      _normalizeDocType(widget.profile.identityDocument?.type);
  late String? _birthday = widget.profile.formattedBirthday;
  late int? _placeKey = widget.profile.placeKey;
  late final Set<int> _selectedClubKeys =
      widget.profile.clubs.map((c) => c.clubKey).toSet();
  late final List<_PhoneControllers> _phoneRows = widget.profile.phones
      .map(
        (p) => _PhoneControllers(
          areaCode: p.areaCode,
          operatorCode: p.operatorCode,
          phoneNumber: p.phoneNumber,
        ),
      )
      .toList();

  static String _normalizeSex(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower == 'f' || lower.startsWith('fem')) return 'Femenino';
    return 'Masculino';
  }

  static String _normalizeDocType(String? raw) {
    final upper = (raw ?? 'V').trim().toUpperCase();
    if (upper == 'E' || upper == 'P') return upper;
    return 'V';
  }

  @override
  void dispose() {
    _firstName.dispose();
    _secondName.dispose();
    _firstLastname.dispose();
    _secondLastname.dispose();
    _docNumber.dispose();
    for (final row in _phoneRows) {
      row.dispose();
    }
    super.dispose();
  }

  Future<void> _pickBirthday() async {
    final now = DateTime.now();
    final initial = _birthday != null
        ? (DateTime.tryParse(_birthday!) ?? DateTime(now.year - 25))
        : DateTime(now.year - 25);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: DateTime(1920),
      lastDate: now,
      helpText: 'Fecha de nacimiento',
    );
    if (picked != null && mounted) {
      final y = picked.year.toString().padLeft(4, '0');
      final m = picked.month.toString().padLeft(2, '0');
      final d = picked.day.toString().padLeft(2, '0');
      setState(() => _birthday = '$y-$m-$d');
    }
  }

  void _addPhone() {
    setState(() => _phoneRows.add(_PhoneControllers()));
  }

  void _removePhone(int index) {
    setState(() {
      _phoneRows[index].dispose();
      _phoneRows.removeAt(index);
    });
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final vm = context.read<ProfileViewModel>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final phones = <PlayerPhone>[];
    for (final row in _phoneRows) {
      final area = row.area.text.trim();
      final op = row.operator.text.trim();
      final numText = row.number.text.trim();
      if (area.isNotEmpty && op.isNotEmpty && numText.isNotEmpty) {
        phones.add(
          PlayerPhone(areaCode: area, operatorCode: op, phoneNumber: numText),
        );
      }
    }

    final docText = _docNumber.text.trim();
    final ok = await vm.updateProfile(
      UpdateMyProfileRequestDto(
        firstName: _firstName.text,
        secondName: _secondName.text,
        firstLastname: _firstLastname.text,
        secondLastname: _secondLastname.text,
        sex: _sex,
        birthday: _birthday,
        placeKey: _placeKey,
        includePlaceKey: widget.places.isNotEmpty || _placeKey != null,
        identityDocument: docText.isNotEmpty
            ? PlayerIdentityDocument(type: _docType, docNumber: docText)
            : null,
        phones: phones,
        clubsKeys: widget.clubs.isNotEmpty
            ? _selectedClubKeys.toList(growable: false)
            : null,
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
    final places = vm.places.isNotEmpty ? vm.places : widget.places;
    final clubs = vm.clubs.isNotEmpty ? vm.clubs : widget.clubs;

    final validPlaceKeys = places.map((p) => p.placeKey).toSet();
    final dropdownPlaceValue =
        (_placeKey != null && validPlaceKeys.contains(_placeKey))
            ? _placeKey
            : null;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: AppTheme.borderColor(context),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Text(
                'Editar perfil deportivo',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppTheme.headingColor(context),
                    ),
              ),
              const SizedBox(height: 16),
              if (vm.mutationError != null) ...<Widget>[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.isDark(context)
                        ? AppTheme.darkDangerSoft
                        : AppTheme.brandDangerSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    vm.mutationError!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              _SectionTitle('Información personal'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _firstName,
                maxLength: 50,
                decoration: const InputDecoration(
                  labelText: 'Primer nombre *',
                  counterText: '',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Campo obligatorio.' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _secondName,
                maxLength: 50,
                decoration: const InputDecoration(
                  labelText: 'Segundo nombre (opcional)',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _firstLastname,
                maxLength: 50,
                decoration: const InputDecoration(
                  labelText: 'Primer apellido *',
                  counterText: '',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Campo obligatorio.' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _secondLastname,
                maxLength: 50,
                decoration: const InputDecoration(
                  labelText: 'Segundo apellido (opcional)',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: InkWell(
                      onTap: _pickBirthday,
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'Fecha de nacimiento',
                          suffixIcon: _birthday != null
                              ? IconButton(
                                  tooltip: 'Limpiar fecha',
                                  icon: const Icon(Icons.close, size: 18),
                                  onPressed: () =>
                                      setState(() => _birthday = null),
                                )
                              : const Icon(Icons.calendar_today_outlined, size: 18),
                        ),
                        child: Text(
                          _birthday ?? 'Seleccionar fecha',
                          style: TextStyle(
                            color: _birthday != null
                                ? AppTheme.textPrimary(context)
                                : AppTheme.textMuted(context),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _sex,
                decoration: const InputDecoration(labelText: 'Sexo *'),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem(value: 'Masculino', child: Text('Masculino')),
                  DropdownMenuItem(value: 'Femenino', child: Text('Femenino')),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _sex = value);
                },
              ),
              const SizedBox(height: 16),
              _SectionTitle('Documento de identidad'),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    width: 86,
                    child: DropdownButtonFormField<String>(
                      initialValue: _docType,
                      decoration: const InputDecoration(labelText: 'Tipo'),
                      items: const <DropdownMenuItem<String>>[
                        DropdownMenuItem(value: 'V', child: Text('V')),
                        DropdownMenuItem(value: 'E', child: Text('E')),
                        DropdownMenuItem(value: 'P', child: Text('P')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _docType = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: _docNumber,
                      maxLength: 50,
                      keyboardType: TextInputType.text,
                      decoration: const InputDecoration(
                        labelText: 'Número de documento',
                        counterText: '',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _SectionTitle('Ubicación'),
              const SizedBox(height: 8),
              if (places.isEmpty)
                InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Ciudad / Estado',
                  ),
                  child: Text(
                    widget.profile.placeName ?? 'Catálogo no disponible sin red',
                    style: TextStyle(color: AppTheme.textMuted(context)),
                  ),
                )
              else
                DropdownButtonFormField<int?>(
                  initialValue: dropdownPlaceValue,
                  isExpanded: true,
                  decoration:
                      const InputDecoration(labelText: 'Ciudad / Estado'),
                  items: <DropdownMenuItem<int?>>[
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Sin especificar'),
                    ),
                    ...places.map(
                      (p) => DropdownMenuItem<int?>(
                        value: p.placeKey,
                        child: Text(
                          p.displayLabel,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) => setState(() => _placeKey = value),
                ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  _SectionTitle('Teléfonos de contacto'),
                  TextButton.icon(
                    onPressed: _addPhone,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Agregar'),
                  ),
                ],
              ),
              if (_phoneRows.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Sin teléfonos registrados.',
                    style: TextStyle(
                      color: AppTheme.textMuted(context),
                      fontSize: 13,
                    ),
                  ),
                )
              else
                ..._phoneRows.asMap().entries.map((entry) {
                  final i = entry.key;
                  final row = entry.value;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        SizedBox(
                          width: 68,
                          child: TextFormField(
                            controller: row.area,
                            maxLength: 10,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'País',
                              hintText: '+58',
                              counterText: '',
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                            ),
                            validator: (v) =>
                                (v == null || v.trim().isEmpty) ? 'Req.' : null,
                          ),
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 72,
                          child: TextFormField(
                            controller: row.operator,
                            maxLength: 10,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Oper.',
                              hintText: '412',
                              counterText: '',
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                            ),
                            validator: (v) =>
                                (v == null || v.trim().isEmpty) ? 'Req.' : null,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextFormField(
                            controller: row.number,
                            maxLength: 20,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Número',
                              hintText: '1234567',
                              counterText: '',
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                            ),
                            validator: (v) =>
                                (v == null || v.trim().isEmpty) ? 'Req.' : null,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Quitar teléfono',
                          icon: Icon(
                            Icons.delete_outline,
                            color: Theme.of(context).colorScheme.error,
                          ),
                          onPressed: () => _removePhone(i),
                        ),
                      ],
                    ),
                  );
                }),
              if (clubs.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                _SectionTitle('Clubes afiliados'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: clubs.map((club) {
                    final selected = _selectedClubKeys.contains(club.clubKey);
                    return FilterChip(
                      label: Text(club.clubName),
                      selected: selected,
                      onSelected: (value) {
                        setState(() {
                          if (value) {
                            _selectedClubKeys.add(club.clubKey);
                          } else {
                            _selectedClubKeys.remove(club.clubKey);
                          }
                        });
                      },
                    );
                  }).toList(growable: false),
                ),
              ],
              const SizedBox(height: 20),
              OfflineGuard(
                isOnline: isOnline,
                child: ElevatedButton(
                  onPressed: vm.isMutating ? null : _submit,
                  child: vm.isMutating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Guardar cambios'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: AppTheme.headingColor(context),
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
              style: TextStyle(color: AppTheme.textMuted(context), fontSize: 13),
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
