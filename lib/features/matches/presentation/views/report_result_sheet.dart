import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../../core/network/connectivity_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/offline_guard.dart';
import '../../domain/models/pending_results.dart';

typedef SubmitProposalCallback = Future<String?> Function({
  required String status,
  int? winnerSlot,
  List<SetScoreInput>? sets,
});

/// Opens the native score-reporting sheet mirroring the web modal
/// (`player-match-report-modal.ts`): `COMPLETED`, `WALKOVER`, and `RETIRED`,
/// up to 5 sets, `Tie-break` / `Super TB` toggles, live winner preview, and
/// edit-proposal prefill.
Future<bool> showReportResultSheet(
  BuildContext context, {
  required String slot1Label,
  required String slot2Label,
  MatchProposalSummary? editingProposal,
  required SubmitProposalCallback onSubmit,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _ReportResultSheet(
      slot1Label: slot1Label,
      slot2Label: slot2Label,
      editingProposal: editingProposal,
      onSubmit: onSubmit,
    ),
  );
  return result == true;
}

class _EditableSet {
  _EditableSet({
    required this.setNumber,
    required int gamesOne,
    required int gamesTwo,
    this.tieBreak = false,
    this.superTieBreak = false,
    int? tieOne,
    int? tieTwo,
  })  : gamesOneCtrl = TextEditingController(text: '$gamesOne'),
        gamesTwoCtrl = TextEditingController(text: '$gamesTwo'),
        tieOneCtrl = TextEditingController(text: tieOne == null ? '' : '$tieOne'),
        tieTwoCtrl = TextEditingController(text: tieTwo == null ? '' : '$tieTwo');

  int setNumber;
  final TextEditingController gamesOneCtrl;
  final TextEditingController gamesTwoCtrl;
  final TextEditingController tieOneCtrl;
  final TextEditingController tieTwoCtrl;
  bool tieBreak;
  bool superTieBreak;

  void dispose() {
    gamesOneCtrl.dispose();
    gamesTwoCtrl.dispose();
    tieOneCtrl.dispose();
    tieTwoCtrl.dispose();
  }
}

class _ReportResultSheet extends StatefulWidget {
  const _ReportResultSheet({
    required this.slot1Label,
    required this.slot2Label,
    this.editingProposal,
    required this.onSubmit,
  });

  final String slot1Label;
  final String slot2Label;
  final MatchProposalSummary? editingProposal;
  final SubmitProposalCallback onSubmit;

  @override
  State<_ReportResultSheet> createState() => _ReportResultSheetState();
}

class _ReportResultSheetState extends State<_ReportResultSheet> {
  late String _status;
  late int _winnerSlot;
  final List<_EditableSet> _sets = <_EditableSet>[];
  bool _submitting = false;
  String? _error;

  bool get _isEditMode => widget.editingProposal != null;

  @override
  void initState() {
    super.initState();
    final ep = widget.editingProposal;
    if (ep != null) {
      _status = ep.proposedStatus ?? 'COMPLETED';
      _winnerSlot = ep.winnerSlot == 2 ? 2 : 1;
      if (ep.proposedSets.isNotEmpty) {
        for (final s in ep.proposedSets) {
          _sets.add(
            _EditableSet(
              setNumber: s.setNumber,
              gamesOne: s.gamesPlayerOne,
              gamesTwo: s.gamesPlayerTwo,
              tieBreak: s.tieBreak ?? false,
              superTieBreak: s.superTieBreak ?? false,
              tieOne: s.tiePlayerOne,
              tieTwo: s.tiePlayerTwo,
            ),
          );
        }
      } else {
        _addDefaultSets();
      }
    } else {
      _status = 'COMPLETED';
      _winnerSlot = 1;
      _addDefaultSets();
    }
  }

  void _addDefaultSets() {
    _sets.add(_EditableSet(setNumber: 1, gamesOne: 6, gamesTwo: 0));
    _sets.add(_EditableSet(setNumber: 2, gamesOne: 6, gamesTwo: 0));
  }

  @override
  void dispose() {
    for (final s in _sets) {
      s.dispose();
    }
    super.dispose();
  }

  ({int? slot, String label, bool isTie}) get _winnerPreview {
    if (_status != 'COMPLETED') {
      final label = _winnerSlot == 1 ? widget.slot1Label : widget.slot2Label;
      return (slot: _winnerSlot, label: label, isTie: false);
    }

    var s1 = 0;
    var s2 = 0;
    for (final s in _sets) {
      final g1 = int.tryParse(s.gamesOneCtrl.text.trim());
      final g2 = int.tryParse(s.gamesTwoCtrl.text.trim());
      if (g1 == null || g2 == null) continue;
      if (g1 > g2) {
        s1 += 1;
      } else if (g2 > g1) {
        s2 += 1;
      } else if (s.tieBreak || s.superTieBreak) {
        final t1 = int.tryParse(s.tieOneCtrl.text.trim()) ?? 0;
        final t2 = int.tryParse(s.tieTwoCtrl.text.trim()) ?? 0;
        if (t1 > t2) s1 += 1;
        if (t2 > t1) s2 += 1;
      }
    }
    if (s1 == s2) return (slot: null, label: '', isTie: true);
    final slot = s1 > s2 ? 1 : 2;
    return (
      slot: slot,
      label: slot == 1 ? widget.slot1Label : widget.slot2Label,
      isTie: false,
    );
  }

  void _addSet() {
    if (_sets.length >= 5) return;
    HapticFeedback.selectionClick();
    setState(() {
      _sets.add(
        _EditableSet(
          setNumber: _sets.length + 1,
          gamesOne: 6,
          gamesTwo: 0,
        ),
      );
    });
  }

  void _removeSet(int index) {
    if (_sets.length <= 1) return;
    HapticFeedback.selectionClick();
    setState(() {
      final removed = _sets.removeAt(index);
      removed.dispose();
      for (var i = 0; i < _sets.length; i++) {
        _sets[i].setNumber = i + 1;
      }
    });
  }

  Future<void> _submit() async {
    final sanitizedSets = <SetScoreInput>[];

    if (_status == 'COMPLETED' && _sets.isEmpty) {
      setState(() => _error = 'Agrega al menos un set para enviar la propuesta.');
      return;
    }

    if (_status != 'WALKOVER') {
      var w1 = 0;
      var w2 = 0;
      for (final s in _sets) {
        final g1 = int.tryParse(s.gamesOneCtrl.text.trim());
        final g2 = int.tryParse(s.gamesTwoCtrl.text.trim());
        if (g1 == null || g2 == null || g1 < 0 || g2 < 0) {
          setState(
            () => _error =
                'Los games del set ${s.setNumber} deben ser enteros >= 0.',
          );
          return;
        }
        final hasTb = s.tieBreak || s.superTieBreak;
        int? t1;
        int? t2;
        if (hasTb) {
          t1 = int.tryParse(s.tieOneCtrl.text.trim());
          t2 = int.tryParse(s.tieTwoCtrl.text.trim());
          if (t1 == null || t2 == null || t1 < 0 || t2 < 0) {
            setState(
              () => _error =
                  'Indica ambos puntajes de tie-break en el set ${s.setNumber}.',
            );
            return;
          }
        }
        if (g1 > g2) {
          w1 += 1;
        } else if (g2 > g1) {
          w2 += 1;
        } else if (hasTb && t1 != t2) {
          if ((t1 ?? 0) > (t2 ?? 0)) {
            w1 += 1;
          } else {
            w2 += 1;
          }
        } else if (_status == 'COMPLETED') {
          setState(
            () => _error =
                'El set ${s.setNumber} no puede terminar empatado sin tie-break.',
          );
          return;
        }

        sanitizedSets.add(
          SetScoreInput(
            setNumber: s.setNumber,
            gamesPlayerOne: g1,
            gamesPlayerTwo: g2,
            tieBreak: s.tieBreak,
            tiePlayerOne: hasTb ? t1 : null,
            tiePlayerTwo: hasTb ? t2 : null,
            superTieBreak: s.superTieBreak,
          ),
        );
      }

      if (_status == 'COMPLETED' && w1 == w2) {
        setState(
          () => _error = 'El partido no puede terminar empatado en sets ganados.',
        );
        return;
      }
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    final errorMessage = await widget.onSubmit(
      status: _status,
      winnerSlot: _status == 'COMPLETED' ? null : _winnerSlot,
      sets: sanitizedSets,
    );

    if (!mounted) return;

    if (errorMessage != null) {
      setState(() {
        _submitting = false;
        _error = errorMessage;
      });
      return;
    }

    HapticFeedback.mediumImpact();
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final isOnline = context.watch<ConnectivityService?>()?.isOnline ?? true;
    final scheme = Theme.of(context).colorScheme;
    final isDark = AppTheme.isDark(context);
    final preview = _winnerPreview;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(top: 10, bottom: 8),
              decoration: BoxDecoration(
                color: AppTheme.borderColor(context),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 8, 10),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          _isEditMode
                              ? 'Editar propuesta de resultado'
                              : 'Reportar resultado',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.headingColor(context),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.slot1Label} vs ${widget.slot2Label}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.textMuted(context),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    icon: const Icon(Icons.close),
                    onPressed: _submitting
                        ? null
                        : () => Navigator.of(context).pop(false),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      'Estado del partido',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<String>(
                        segments: const <ButtonSegment<String>>[
                          ButtonSegment(
                            value: 'COMPLETED',
                            label: Text('Normal'),
                          ),
                          ButtonSegment(
                            value: 'WALKOVER',
                            label: Text('W.O.'),
                          ),
                          ButtonSegment(
                            value: 'RETIRED',
                            label: Text('Retiro'),
                          ),
                        ],
                        selected: <String>{_status},
                        onSelectionChanged: (selected) {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _status = selected.first;
                            _error = null;
                          });
                        },
                      ),
                    ),
                    if (_status != 'COMPLETED') ...<Widget>[
                      const SizedBox(height: 14),
                      Text(
                        'Ganador',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary(context),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _WinnerChoiceButton(
                              label: widget.slot1Label,
                              selected: _winnerSlot == 1,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _winnerSlot = 1);
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _WinnerChoiceButton(
                              label: widget.slot2Label,
                              selected: _winnerSlot == 2,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _winnerSlot = 2);
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (_status != 'WALKOVER') ...<Widget>[
                      const SizedBox(height: 16),
                      Row(
                        children: <Widget>[
                          Text(
                            _status == 'RETIRED'
                                ? 'Marcador hasta el retiro'
                                : 'Sets jugados',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary(context),
                            ),
                          ),
                          const Spacer(),
                          if (_sets.length < 5)
                            TextButton.icon(
                              onPressed: _addSet,
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('Agregar set'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ...List<Widget>.generate(_sets.length, (index) {
                        final setItem = _sets[index];
                        return _SetEditorCard(
                          setItem: setItem,
                          slot1Label: widget.slot1Label,
                          slot2Label: widget.slot2Label,
                          canRemove: _sets.length > 1,
                          onRemove: () => _removeSet(index),
                          onChanged: () => setState(() => _error = null),
                        );
                      }),
                    ],
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: preview.isTie
                            ? (isDark
                                ? AppTheme.darkWarningSoft
                                : AppTheme.brandWarningSoft)
                            : (isDark
                                ? AppTheme.darkSecondarySoft
                                : AppTheme.brandSecondarySoft),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: preview.isTie
                              ? (isDark
                                  ? AppTheme.darkWarning
                                  : const Color(0xFFFDE68A))
                              : (isDark
                                  ? AppTheme.darkSecondaryBorder
                                  : AppTheme.brandSecondaryBorder),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            preview.isTie
                                ? Icons.info_outline
                                : Icons.emoji_events_outlined,
                            size: 18,
                            color: preview.isTie
                                ? (isDark
                                    ? AppTheme.darkWarning
                                    : AppTheme.brandWarning)
                                : (isDark
                                    ? AppTheme.darkSecondary
                                    : AppTheme.brandSecondary),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              preview.isTie
                                  ? 'Empate en sets: ajusta el marcador para definir ganador.'
                                  : 'Ganador previsto: ${preview.label}',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: preview.isTie
                                    ? (isDark
                                        ? AppTheme.darkWarning
                                        : AppTheme.brandWarning)
                                    : (isDark
                                        ? AppTheme.darkSecondary
                                        : AppTheme.brandSecondary),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_error != null) ...<Widget>[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppTheme.darkDangerSoft
                              : AppTheme.brandDangerSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _error!,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: scheme.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    OfflineGuard(
                      isOnline: isOnline,
                      child: SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _submitting ? null : _submit,
                          icon: _submitting
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.send_rounded, size: 18),
                          label: Text(
                            _isEditMode
                                ? 'Guardar cambios'
                                : 'Enviar propuesta',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WinnerChoiceButton extends StatelessWidget {
  const _WinnerChoiceButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        constraints: const BoxConstraints(minHeight: AppTheme.minTapTarget),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? scheme.primaryContainer
              : AppTheme.subtleSurface(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? scheme.primary : AppTheme.borderColor(context),
            width: selected ? 1.6 : 1,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected ? scheme.primary : AppTheme.textPrimary(context),
          ),
        ),
      ),
    );
  }
}

class _SetEditorCard extends StatelessWidget {
  const _SetEditorCard({
    required this.setItem,
    required this.slot1Label,
    required this.slot2Label,
    required this.canRemove,
    required this.onRemove,
    required this.onChanged,
  });

  final _EditableSet setItem;
  final String slot1Label;
  final String slot2Label;
  final bool canRemove;
  final VoidCallback onRemove;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final hasTb = setItem.tieBreak || setItem.superTieBreak;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.subtleSurface(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                'Set ${setItem.setNumber}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.headingColor(context),
                ),
              ),
              const Spacer(),
              FilterChip(
                label: const Text('Tie-break'),
                selected: setItem.tieBreak,
                visualDensity: VisualDensity.compact,
                onSelected: (value) {
                  setItem.tieBreak = value;
                  if (value) setItem.superTieBreak = false;
                  onChanged();
                },
              ),
              const SizedBox(width: 6),
              FilterChip(
                label: const Text('Super TB'),
                selected: setItem.superTieBreak,
                visualDensity: VisualDensity.compact,
                onSelected: (value) {
                  setItem.superTieBreak = value;
                  if (value) setItem.tieBreak = false;
                  onChanged();
                },
              ),
              if (canRemove)
                IconButton(
                  tooltip: 'Quitar set',
                  visualDensity: VisualDensity.compact,
                  onPressed: onRemove,
                  icon: Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: _ScoreField(
                  controller: setItem.gamesOneCtrl,
                  label: slot1Label,
                  onChanged: onChanged,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  '—',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textMuted(context),
                  ),
                ),
              ),
              Expanded(
                child: _ScoreField(
                  controller: setItem.gamesTwoCtrl,
                  label: slot2Label,
                  onChanged: onChanged,
                ),
              ),
            ],
          ),
          if (hasTb) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              setItem.superTieBreak
                  ? 'Puntaje Super Tie-break'
                  : 'Puntaje Tie-break',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.textMuted(context),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                Expanded(
                  child: _ScoreField(
                    controller: setItem.tieOneCtrl,
                    label: 'TB Jug. 1',
                    onChanged: onChanged,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    '—',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textMuted(context),
                    ),
                  ),
                ),
                Expanded(
                  child: _ScoreField(
                    controller: setItem.tieTwoCtrl,
                    label: 'TB Jug. 2',
                    onChanged: onChanged,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ScoreField extends StatelessWidget {
  const _ScoreField({
    required this.controller,
    required this.label,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      textAlign: TextAlign.center,
      inputFormatters: <TextInputFormatter>[
        FilteringTextInputFormatter.digitsOnly,
      ],
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w800,
        color: AppTheme.textPrimary(context),
      ).tabular,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontSize: 11.5),
        floatingLabelBehavior: FloatingLabelBehavior.always,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      ),
      onChanged: (_) => onChanged(),
    );
  }
}
