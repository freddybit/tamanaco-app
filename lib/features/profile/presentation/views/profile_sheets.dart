import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/connectivity_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_network_image.dart';
import '../../../../core/widgets/offline_guard.dart';
import '../../data/dtos/profile_dtos.dart';
import '../../data/services/profile_photo_picker_service.dart';
import '../../domain/models/place_hierarchy.dart';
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

final class _PhotoSlotDraft {
  _PhotoSlotDraft({
    required this.objectKey,
    required this.previewUrl,
  });

  String? objectKey;
  String? previewUrl;
  Uint8List? previewBytes;
  bool isDirty = false;
  PhotoUploadStage stage = PhotoUploadStage.idle;
  double progress = 0;
  String? errorMessage;

  bool get isBusy =>
      stage == PhotoUploadStage.compressing ||
      stage == PhotoUploadStage.uploading;

  bool get hasPhoto {
    if (previewBytes != null && previewBytes!.isNotEmpty) return true;
    final url = previewUrl?.trim();
    if (url != null && url.isNotEmpty) return true;
    final key = objectKey?.trim();
    return key != null && key.isNotEmpty;
  }

  _PhotoSlotSnapshot snapshot() => _PhotoSlotSnapshot(
        objectKey: objectKey,
        previewUrl: previewUrl,
        previewBytes: previewBytes,
        isDirty: isDirty,
      );

  void restore(_PhotoSlotSnapshot snap) {
    objectKey = snap.objectKey;
    previewUrl = snap.previewUrl;
    previewBytes = snap.previewBytes;
    isDirty = snap.isDirty;
  }

  void markRemoved() {
    objectKey = null;
    previewUrl = null;
    previewBytes = null;
    isDirty = true;
    stage = PhotoUploadStage.idle;
    progress = 0;
    errorMessage = null;
  }
}

final class _PhotoSlotSnapshot {
  const _PhotoSlotSnapshot({
    required this.objectKey,
    required this.previewUrl,
    required this.previewBytes,
    required this.isDirty,
  });

  final String? objectKey;
  final String? previewUrl;
  final Uint8List? previewBytes;
  final bool isDirty;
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

  int? _selectedStateKey;
  int? _selectedMunicipalityKey;
  bool _placeSelectionInitialized = false;

  late final _PhotoSlotDraft _photoOne = _PhotoSlotDraft(
    objectKey: widget.profile.photoOne,
    previewUrl: widget.profile.photoOneUrl ?? widget.profile.photoOne,
  );
  late final _PhotoSlotDraft _photoTwo = _PhotoSlotDraft(
    objectKey: widget.profile.photoTwo,
    previewUrl: widget.profile.photoTwoUrl ?? widget.profile.photoTwo,
  );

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
  void initState() {
    super.initState();
    _initPlaceSelection(widget.places);
  }

  void _initPlaceSelection(List<PlayerPlaceOption> places) {
    if (_placeSelectionInitialized || places.isEmpty) return;
    final hierarchy = PlaceHierarchy(places);
    if (hierarchy.states.isEmpty) return;
    final selection = hierarchy.resolveInitialSelection(widget.profile.placeKey);
    _selectedStateKey = selection.stateKey;
    _selectedMunicipalityKey = selection.municipalityKey;
    _placeSelectionInitialized = true;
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

  Future<void> _chooseAndUploadPhoto(_PhotoSlotDraft slot, int slotNumber) async {
    if (slot.isBusy) return;
    final source = await showModalBottomSheet<ProfilePhotoSource>(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Text(
                  'Elegir foto $slotNumber',
                  style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.headingColor(sheetContext),
                      ),
                ),
              ),
              ListTile(
                key: const ValueKey<String>('photo-source-gallery'),
                minTileHeight: 48,
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Galería'),
                onTap: () => Navigator.of(sheetContext).pop(
                  ProfilePhotoSource.gallery,
                ),
              ),
              ListTile(
                key: const ValueKey<String>('photo-source-camera'),
                minTileHeight: 48,
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Cámara'),
                onTap: () => Navigator.of(sheetContext).pop(
                  ProfilePhotoSource.camera,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;

    final vm = context.read<ProfileViewModel>();
    final previous = slot.snapshot();

    try {
      final uploaded = await vm.pickAndUploadPhoto(
        source: source,
        onStateChanged: (stage, progress, previewBytes) {
          if (!mounted) return;
          setState(() {
            slot.stage = stage;
            slot.progress = progress;
            slot.errorMessage = null;
            if (previewBytes != null) {
              slot.previewBytes = previewBytes;
            }
          });
        },
      );
      if (!mounted) return;
      if (uploaded == null) {
        setState(() {
          slot.restore(previous);
          slot.stage = PhotoUploadStage.idle;
          slot.progress = 0;
          slot.errorMessage = null;
        });
        return;
      }

      setState(() {
        slot.objectKey = uploaded.objectKey;
        slot.previewUrl = uploaded.publicUrl;
        slot.isDirty = true;
        slot.stage = PhotoUploadStage.done;
        slot.progress = 1.0;
        slot.errorMessage = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        slot.restore(previous);
        slot.stage = PhotoUploadStage.error;
        slot.progress = 0;
        slot.errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        slot.restore(previous);
        slot.stage = PhotoUploadStage.error;
        slot.progress = 0;
        slot.errorMessage = 'No se pudo subir la imagen. Intenta de nuevo.';
      });
    }
  }

  void _removePhoto(_PhotoSlotDraft slot) {
    if (slot.isBusy) return;
    setState(slot.markRemoved);
  }

  Future<void> _submit() async {
    if (_photoOne.isBusy || _photoTwo.isBusy) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final vm = context.read<ProfileViewModel>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final places = vm.places.isNotEmpty ? vm.places : widget.places;
    final clubs = vm.clubs.isNotEmpty ? vm.clubs : widget.clubs;
    final hierarchy = PlaceHierarchy(places);
    final hasPlacesCatalog = places.isNotEmpty && hierarchy.states.isNotEmpty;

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
        placeKey: hasPlacesCatalog
            ? PlaceHierarchy.resolvePlaceKeyForSave(
                stateKey: _selectedStateKey,
                municipalityKey: _selectedMunicipalityKey,
              )
            : widget.profile.placeKey,
        includePlaceKey: hasPlacesCatalog,
        photoOne: _photoOne.objectKey,
        includePhotoOne: _photoOne.isDirty,
        photoTwo: _photoTwo.objectKey,
        includePhotoTwo: _photoTwo.isDirty,
        identityDocument: docText.isNotEmpty
            ? PlayerIdentityDocument(type: _docType, docNumber: docText)
            : null,
        phones: phones,
        clubsKeys: clubs.isNotEmpty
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

    if (!_placeSelectionInitialized && places.isNotEmpty) {
      _initPlaceSelection(places);
    }

    final hierarchy = PlaceHierarchy(places);
    final states = hierarchy.states;
    final validStateKeys = states.map((s) => s.placeKey).toSet();
    final dropdownStateValue =
        (_selectedStateKey != null && validStateKeys.contains(_selectedStateKey))
            ? _selectedStateKey
            : null;
    final municipalities = hierarchy.municipalitiesForState(dropdownStateValue);
    final validMunicipalityKeys = municipalities.map((m) => m.placeKey).toSet();
    final dropdownMunicipalityValue = (_selectedMunicipalityKey != null &&
            validMunicipalityKeys.contains(_selectedMunicipalityKey))
        ? _selectedMunicipalityKey
        : null;
    final isAnyPhotoBusy = _photoOne.isBusy || _photoTwo.isBusy;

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
              _SectionTitle('Fotos de perfil'),
              const SizedBox(height: 8),
              OfflineGuard(
                isOnline: isOnline,
                offlineMessage:
                    'Necesitas conexión a internet para cambiar o eliminar fotos.',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _PhotoSlotCard(
                      slotNumber: 1,
                      title: 'Foto 1',
                      subtitle: 'Foto principal del perfil',
                      fullName: widget.profile.fullName,
                      draft: _photoOne,
                      useAvatarPlaceholder: true,
                      enabled: isOnline && !vm.isMutating,
                      onPick: () => _chooseAndUploadPhoto(_photoOne, 1),
                      onRemove: () => _removePhoto(_photoOne),
                    ),
                    const SizedBox(height: 10),
                    _PhotoSlotCard(
                      slotNumber: 2,
                      title: 'Foto 2',
                      subtitle: 'Foto secundaria opcional',
                      fullName: widget.profile.fullName,
                      draft: _photoTwo,
                      useAvatarPlaceholder: false,
                      enabled: isOnline && !vm.isMutating,
                      onPick: () => _chooseAndUploadPhoto(_photoTwo, 2),
                      onRemove: () => _removePhoto(_photoTwo),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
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
              if (places.isEmpty || states.isEmpty)
                InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Estado / Municipio',
                  ),
                  child: Text(
                    widget.profile.placeName ??
                        'Catálogo no disponible sin conexión',
                    style: TextStyle(color: AppTheme.textMuted(context)),
                  ),
                )
              else ...<Widget>[
                DropdownButtonFormField<int?>(
                  key: const ValueKey<String>('profile-state-dropdown'),
                  initialValue: dropdownStateValue,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Estado'),
                  items: <DropdownMenuItem<int?>>[
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Sin especificar'),
                    ),
                    ...states.map(
                      (s) => DropdownMenuItem<int?>(
                        value: s.placeKey,
                        child: Text(
                          s.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    final next = hierarchy.onStateChanged(
                      value,
                      currentMunicipalityKey: _selectedMunicipalityKey,
                    );
                    setState(() {
                      _selectedStateKey = next.stateKey;
                      _selectedMunicipalityKey = next.municipalityKey;
                    });
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int?>(
                  key: ValueKey<String>(
                    'profile-municipality-dropdown-${dropdownStateValue ?? 'none'}',
                  ),
                  initialValue: dropdownMunicipalityValue,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Municipio',
                    helperText: dropdownStateValue == null
                        ? 'Selecciona primero un estado'
                        : (dropdownMunicipalityValue == null
                            ? 'Opcional: elige un municipio para mayor precisión'
                            : null),
                    helperMaxLines: 2,
                  ),
                  items: <DropdownMenuItem<int?>>[
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Sin especificar'),
                    ),
                    ...municipalities.map(
                      (m) => DropdownMenuItem<int?>(
                        value: m.placeKey,
                        child: Text(
                          m.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: dropdownStateValue == null
                      ? null
                      : (value) =>
                          setState(() => _selectedMunicipalityKey = value),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  const Expanded(
                    child: _SectionTitle('Teléfonos de contacto'),
                  ),
                  const SizedBox(width: 8),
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
                  onPressed: (vm.isMutating || isAnyPhotoBusy) ? null : _submit,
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

class _PhotoSlotCard extends StatelessWidget {
  const _PhotoSlotCard({
    required this.slotNumber,
    required this.title,
    required this.subtitle,
    required this.fullName,
    required this.draft,
    required this.useAvatarPlaceholder,
    required this.enabled,
    required this.onPick,
    required this.onRemove,
  });

  final int slotNumber;
  final String title;
  final String subtitle;
  final String fullName;
  final _PhotoSlotDraft draft;
  final bool useAvatarPlaceholder;
  final bool enabled;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  Widget _buildPreview(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholder = useAvatarPlaceholder
        ? PlayerAvatar(
            name: fullName,
            radius: 34,
          )
        : Container(
            width: 68,
            height: 68,
            color: AppTheme.subtleSurface(context),
            alignment: Alignment.center,
            child: Icon(
              Icons.add_a_photo_outlined,
              color: AppTheme.textMuted(context),
              size: 26,
            ),
          );

    if (draft.previewBytes != null && draft.previewBytes!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.memory(
          draft.previewBytes!,
          width: 68,
          height: 68,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => placeholder,
        ),
      );
    }

    final imageProvider = resolveRemoteImageProvider(draft.previewUrl);
    if (imageProvider != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image(
          image: imageProvider,
          width: 68,
          height: 68,
          fit: BoxFit.cover,
          loadingBuilder: (_, child, progress) =>
              progress == null ? child : placeholder,
          errorBuilder: (_, _, _) => placeholder,
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 68,
        height: 68,
        color: scheme.primaryContainer,
        alignment: Alignment.center,
        child: placeholder,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = AppTheme.isDark(context);
    final successColor =
        isDark ? AppTheme.darkSecondary : AppTheme.brandSecondary;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.subtleSurface(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColor(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _buildPreview(context),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.headingColor(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textMuted(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        OutlinedButton.icon(
                          key: ValueKey<String>('profile-photo-pick-$slotNumber'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(
                              AppTheme.minTapTarget,
                              AppTheme.minTapTarget,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                          onPressed:
                              (enabled && !draft.isBusy) ? onPick : null,
                          icon: const Icon(
                            Icons.photo_camera_outlined,
                            size: 18,
                          ),
                          label: Text(draft.hasPhoto ? 'Cambiar' : 'Agregar'),
                        ),
                        if (draft.hasPhoto)
                          TextButton.icon(
                            key: ValueKey<String>(
                              'profile-photo-remove-$slotNumber',
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: scheme.error,
                              minimumSize: const Size(
                                AppTheme.minTapTarget,
                                AppTheme.minTapTarget,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                            ),
                            onPressed:
                                (enabled && !draft.isBusy) ? onRemove : null,
                            icon: const Icon(Icons.delete_outline, size: 18),
                            label: const Text('Eliminar'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (draft.stage == PhotoUploadStage.compressing) ...<Widget>[
            const SizedBox(height: 10),
            const LinearProgressIndicator(),
            const SizedBox(height: 4),
            Text(
              'Comprimiendo imagen a WebP...',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.textMuted(context),
              ),
            ),
          ] else if (draft.stage == PhotoUploadStage.uploading) ...<Widget>[
            const SizedBox(height: 10),
            LinearProgressIndicator(value: draft.progress),
            const SizedBox(height: 4),
            Text(
              'Subiendo foto (${(draft.progress * 100).round()}%)...',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.textMuted(context),
              ),
            ),
          ] else if (draft.stage == PhotoUploadStage.done) ...<Widget>[
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Icon(Icons.check_circle_outline, size: 16, color: successColor),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Foto lista para guardar',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: successColor,
                    ),
                  ),
                ),
              ],
            ),
          ] else if (draft.stage == PhotoUploadStage.error &&
              draft.errorMessage != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              draft.errorMessage!,
              style: TextStyle(
                fontSize: 12,
                color: scheme.error,
              ),
            ),
          ],
        ],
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
