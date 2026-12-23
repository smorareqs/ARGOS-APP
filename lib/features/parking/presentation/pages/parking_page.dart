import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/hospitality/data/hospitality_repository.dart';
import 'package:argos_app/features/hospitality/models/hospitality.dart';
import 'package:argos_app/features/parking/data/parking_repository.dart';
import 'package:argos_app/features/parking/models/parking.dart';
import 'package:argos_app/features/security/presentation/widgets/security_widgets.dart';
import 'package:argos_app/features/settings/presentation/providers/settings_providers.dart';
import 'package:design_system/design_system.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum _Filter { all, free, taken }

/// Parqueos de hoy: qué espacios están libres y de quién es cada carro. Con
/// `parking.manage` también se asignan, se liberan y se bloquean.
class ParkingPage extends ConsumerStatefulWidget {
  const ParkingPage({super.key});

  @override
  ConsumerState<ParkingPage> createState() => _ParkingPageState();
}

class _ParkingPageState extends ConsumerState<ParkingPage> {
  var _filter = _Filter.all;
  var _query = '';

  Future<void> _refresh() => ref.refresh(parkingTodayProvider.future).then((_) {}, onError: (_) {});

  Future<void> _open(ParkingRow row, bool canManage) async {
    if (row.free && !canManage) return;
    final changed = await showArgosSheet<bool>(
      context,
      builder: (_) => row.free ? _AssignSheet(space: row.space) : _SpaceSheet(row: row, canManage: canManage),
    );
    if (changed == true) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(parkingTodayProvider);
    final rows = async.valueOrNull;
    final canManage = ref.watch(myPermissionsProvider).contains('parking.manage');

    final List<Widget> children;
    if (rows != null) {
      children = _content(rows, canManage);
    } else if (async.isLoading) {
      children = [
        for (var i = 0; i < 5; i++) ...[
          const Skeleton(width: double.infinity, height: 72, radius: CustomDimensions.radiusCard),
          const SizedBox(height: 12),
        ],
      ];
    } else {
      children = [
        ErrorState(
          message: async.error is DioException
              ? 'Sin conexión. Los parqueos necesitan internet.'
              : errorMessage(async.error ?? 'Error'),
          onRetry: _refresh,
        ),
      ];
    }

    return Scaffold(
      backgroundColor: CustomColors.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    shortDay(DateTime.now()).toUpperCase(),
                    style: CustomTypography.label.copyWith(letterSpacing: 1.2, color: CustomColors.textMuted),
                  ),
                  Text('Parqueos', style: CustomTypography.pageTitle),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: CustomColors.primary,
                onRefresh: _refresh,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: children,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(List<ParkingRow> rows, bool canManage) {
    if (rows.isEmpty) {
      return [
        EmptyState(
          icon: CustomIcons.parking,
          title: 'Todavía no hay espacios',
          message: canManage
              ? 'Agrega los espacios de cada edificio desde la web, en Parqueos.'
              : 'Cuando la empresa agregue sus espacios, los verás aquí.',
        ),
      ];
    }
    final free = rows.where((r) => r.free).length;
    final taken = rows.where((r) => r.taken != null).length;
    final shown = [
      for (final r in rows)
        if (r.matches(_query) &&
            switch (_filter) {
              _Filter.all => true,
              _Filter.free => r.free,
              _Filter.taken => r.taken != null,
            })
          r,
    ];
    final byPlace = <String, List<ParkingRow>>{};
    for (final r in shown) {
      (byPlace[r.space.place] ??= []).add(r);
    }
    return [
      SearchField(hintText: 'Placa, espacio o huésped', minLength: 1, onSearch: (q) => setState(() => _query = q)),
      const SizedBox(height: 12),
      FilterChips<_Filter>(
        padding: EdgeInsets.zero,
        options: [
          FilterOption(value: _Filter.all, label: 'Todos · ${rows.length}'),
          FilterOption(value: _Filter.free, label: 'Libres · $free'),
          FilterOption(value: _Filter.taken, label: 'Ocupados · $taken'),
        ],
        selected: {_filter},
        onChanged: (s) => setState(() => _filter = s.firstOrNull ?? _Filter.all),
      ),
      if (shown.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 24),
          child: EmptyState(
            icon: CustomIcons.search,
            title: 'Sin resultados',
            message: _query.isEmpty ? 'Ningún espacio en este grupo.' : 'Nada coincide con "$_query".',
          ),
        ),
      for (final MapEntry(key: place, value: group) in byPlace.entries) ...[
        const SizedBox(height: 22),
        // Completo: el nivel va al final y SectionHeader lo recortaría.
        Text(place.isEmpty ? 'Espacios' : place, style: CustomTypography.sectionTitle),
        const SizedBox(height: 10),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, r) in group.indexed) ...[
                if (i > 0) Divider(height: 1, color: CustomColors.divider),
                _SpaceTile(row: r, onTap: r.free && !canManage ? null : () => _open(r, canManage)),
              ],
            ],
          ),
        ),
      ],
    ];
  }
}

class _SpaceTile extends StatelessWidget {
  const _SpaceTile({required this.row, this.onTap});

  final ParkingRow row;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final taken = row.taken;
    final kind = switch (row.space.kind) {
      'visitor' => 'Para visitas',
      'staff' => 'Para el personal',
      _ => null,
    };
    return AppListTile(
      leading: SizedBox(
        width: 58,
        child: Text(
          row.space.code,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: CustomTypography.mono.copyWith(fontSize: 15, color: CustomColors.primary),
        ),
      ),
      title: taken != null ? taken.guestName : (row.space.blocked ? 'Bloqueado' : 'Libre'),
      subtitle: taken != null ? '${taken.propertyCode} · hasta ${shortDay(parseDay(taken.to))}' : kind,
      trailing: taken != null
          ? PlateTag(taken.plate)
          : row.free && onTap != null
          ? AppChip(label: 'Asignar', onTap: onTap)
          : null,
      showChevron: onTap != null,
      onTap: onTap,
    );
  }
}

/// Un espacio ocupado o bloqueado.
class _SpaceSheet extends ConsumerStatefulWidget {
  const _SpaceSheet({required this.row, required this.canManage});

  final ParkingRow row;
  final bool canManage;

  @override
  ConsumerState<_SpaceSheet> createState() => _SpaceSheetState();
}

class _SpaceSheetState extends ConsumerState<_SpaceSheet> {
  var _busy = false;
  String? _error;

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (!mounted) return;
      showToast(context, done);
      Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = errorMessage(e);
        });
      }
    }
  }

  Future<void> _release(ParkingSpot spot) async {
    final ok = await showConfirmSheet(
      context,
      title: 'Liberar ${spot.spaceCode}',
      message: '${spot.guestName} se queda sin espacio y otra persona lo podrá usar.',
      confirmLabel: 'Liberar',
      destructive: true,
    );
    if (ok) await _run(() => ref.read(hospitalityRepositoryProvider).releaseParking(spot.id), 'Espacio liberado.');
  }

  @override
  Widget build(BuildContext context) {
    final space = widget.row.space;
    final spot = widget.row.taken;
    return SheetScaffold(
      title: 'Espacio ${space.code}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (space.place.isNotEmpty) Text(space.place, style: CustomTypography.bodySmall),
          const SizedBox(height: 14),
          if (spot == null)
            Text('Está bloqueado: no se puede asignar a nadie.', style: CustomTypography.body)
          else ...[
            Align(alignment: Alignment.centerLeft, child: PlateTag(spot.plate)),
            const SizedBox(height: 12),
            Text(spot.guestName, style: CustomTypography.sectionTitle),
            const SizedBox(height: 4),
            Text(
              '${spot.propertyCode} · ${spot.reservationCode}\n'
              '${shortDay(parseDay(spot.from))} a ${shortDay(parseDay(spot.to))}',
              style: CustomTypography.body,
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: CustomTypography.bodySmall.copyWith(color: CustomColors.error)),
          ],
          if (widget.canManage) ...[
            const SizedBox(height: 20),
            if (spot != null)
              DangerButton(label: 'Liberar espacio', isLoading: _busy, onPressed: _busy ? null : () => _release(spot))
            else
              PrimaryButton(
                label: 'Desbloquear',
                isLoading: _busy,
                onPressed: _busy
                    ? null
                    : () => _run(
                        () => ref.read(parkingRepositoryProvider).setBlocked(space.id, blocked: false),
                        'Espacio desbloqueado.',
                      ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Asignar un espacio libre a una estancia (o bloquearlo).
class _AssignSheet extends ConsumerStatefulWidget {
  const _AssignSheet({required this.space});

  final ParkingSpace space;

  @override
  ConsumerState<_AssignSheet> createState() => _AssignSheetState();
}

class _AssignSheetState extends ConsumerState<_AssignSheet> {
  final _plate = TextEditingController();
  final _car = TextEditingController();
  ParkingStay? _stay;
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _plate.dispose();
    _car.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (!mounted) return;
      showToast(context, done);
      Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = errorMessage(e);
        });
      }
    }
  }

  Future<void> _assign() async {
    final stay = _stay;
    final plate = _plate.text.replaceAll(' ', '').toUpperCase();
    if (stay == null) {
      setState(() => _error = 'Elige de quién es el carro.');
      return;
    }
    if (!RegExp(r'^[A-Z0-9-]{5,10}$').hasMatch(plate)) {
      setState(() => _error = 'Revisa la placa: letras, números y guion (p. ej. P123-456).');
      return;
    }
    await _run(
      () => ref
          .read(hospitalityRepositoryProvider)
          .assignParking(
            spaceId: widget.space.id,
            reservationCode: stay.reservationCode,
            plate: plate,
            description: _car.text,
          ),
      'Parqueo asignado.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final space = widget.space;
    final async = ref.watch(parkingStaysProvider);
    final stays = [...?async.valueOrNull]
      ..sort((a, b) {
        // Primero las del mismo edificio y las que llegan antes.
        final near = (a.building == space.building ? 0 : 1) - (b.building == space.building ? 0 : 1);
        return near != 0 ? near : a.from.compareTo(b.from);
      });
    return SheetScaffold(
      title: 'Asignar ${space.code}',
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('¿DE QUIÉN ES EL CARRO?', style: CustomTypography.label),
            const SizedBox(height: 8),
            if (async.hasError)
              Text(errorMessage(async.error!), style: CustomTypography.bodySmall.copyWith(color: CustomColors.error))
            else if (!async.hasValue)
              const Skeleton(width: double.infinity, height: 56, radius: 12)
            else if (stays.isEmpty)
              Text('Ninguna estancia de los próximos días está sin parqueo.', style: CustomTypography.body)
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 236),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final s in stays)
                      AppListTile(
                        title: s.guestName.isEmpty ? s.reservationCode : s.guestName,
                        subtitle: '${s.propertyCode} · ${shortDay(parseDay(s.from))} a ${shortDay(parseDay(s.to))}',
                        trailing: Icon(
                          _stay == s ? CustomIcons.done : CustomIcons.add,
                          color: _stay == s ? CustomColors.success : CustomColors.textMuted,
                          size: 20,
                        ),
                        onTap: () => setState(() => _stay = s),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            LabeledField(
              label: 'Placa',
              field: AppTextField(controller: _plate, hintText: 'P123-456', prefixIcon: CustomIcons.car),
            ),
            const SizedBox(height: 12),
            LabeledField(
              label: 'Vehículo (opcional)',
              field: AppTextField(controller: _car, hintText: 'Marca, modelo y color'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: CustomTypography.bodySmall.copyWith(color: CustomColors.error)),
            ],
            const SizedBox(height: 18),
            PrimaryButton(label: 'Asignar', isLoading: _busy, onPressed: _busy ? null : _assign),
            const SizedBox(height: 4),
            TertiaryButton(
              label: 'Bloquear este espacio',
              onPressed: _busy
                  ? null
                  : () => _run(
                      () => ref.read(parkingRepositoryProvider).setBlocked(space.id, blocked: true),
                      'Espacio bloqueado.',
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
