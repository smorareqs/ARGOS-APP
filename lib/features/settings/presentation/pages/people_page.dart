import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/auth/presentation/providers/auth_state.dart';
import 'package:argos_app/features/auth/presentation/providers/session_controller.dart';
import 'package:argos_app/features/settings/data/people_repository.dart';
import 'package:argos_app/features/settings/models/company_config.dart';
import 'package:argos_app/features/settings/models/permission_catalog.dart';
import 'package:argos_app/features/settings/models/person.dart';
import 'package:argos_app/features/settings/presentation/providers/settings_providers.dart';
import 'package:argos_app/features/settings/presentation/widgets/settings_load.dart';
import 'package:argos_app/features/tickets/data/tickets_repository.dart';
import 'package:argos_app/features/tickets/models/ticket.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Las personas de la empresa: invitar, cambiar de rol y suspender.
class PeoplePage extends ConsumerWidget {
  const PeoplePage({super.key});

  Future<void> _sheet(BuildContext context, WidgetRef ref, Widget sheet) async {
    final changed = await showArgosSheet<bool>(context, builder: (_) => sheet);
    if (changed != true) return;
    ref
      ..invalidate(companyPeopleProvider)
      ..invalidate(companyRolesProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(companyPeopleProvider);
    final auth = ref.watch(sessionControllerProvider);
    final me = auth is AuthSignedIn ? auth.session.user.id : null;
    return FormScaffold(
      title: 'Colaboradores',
      subtitle: 'Quién entra a la app y con qué rol.',
      onBack: () => context.pop(),
      footer: PrimaryButton(
        label: 'Invitar a alguien',
        onPressed: value.hasValue ? () => _sheet(context, ref, const _InviteSheet()) : null,
      ),
      children: [
        SettingsLoad(
          value: value,
          onRetry: () => ref.invalidate(companyPeopleProvider),
          data: (people) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (people.invitations.isNotEmpty) ...[
                const SectionHeader(title: 'Invitaciones enviadas'),
                const SizedBox(height: 12),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (final i in people.invitations)
                        AppListTile(
                          icon: CustomIcons.invitation,
                          title: i.email,
                          subtitle: '${i.roleName} · ${i.expired ? 'venció' : 'sin aceptar'}',
                          onTap: () => _sheet(context, ref, _InvitationSheet(invitation: i)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const SectionHeader(title: 'Personas'),
                const SizedBox(height: 12),
              ],
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (final p in people.members)
                      AppListTile(
                        leading: Avatar(name: p.fullName),
                        title: p.userId == me ? '${p.fullName} (tú)' : p.fullName,
                        subtitle: p.suspended ? '${p.roleName} · suspendido' : p.roleName,
                        // Nadie se cambia el rol ni se suspende a sí mismo.
                        showChevron: p.userId != me,
                        onTap: p.userId == me ? null : () => _sheet(context, ref, _PersonSheet(person: p)),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Guarda algo, cierra la hoja al terminar y muestra el motivo si falla.
mixin _Saving<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  var saving = false;
  String? error;

  Future<void> save(Future<void> Function(PeopleRepository repo) action, String done) async {
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await action(ref.read(peopleRepositoryProvider));
      if (!mounted) return;
      showToast(context, done);
      Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          saving = false;
          error = errorMessage(e);
        });
      }
    }
  }

  List<Widget> get errorText => [
    if (error != null) ...[
      const SizedBox(height: 12),
      Text(error!, style: CustomTypography.bodySmall.copyWith(color: CustomColors.error)),
    ],
  ];
}

/// Los roles que puede dar quien tiene la sesión.
class _RolePicker extends ConsumerWidget {
  const _RolePicker({required this.selected, required this.onChanged});

  final String? selected;
  final ValueChanged<CompanyRole> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mine = ref.watch(myPermissionsProvider);
    return SettingsLoad(
      value: ref.watch(companyRolesProvider),
      onRetry: () => ref.invalidate(companyRolesProvider),
      data: (all) {
        final roles = [
          for (final r in all)
            if (!r.isGuest && r.permissions.every((p) => canGrant(mine, p))) r,
        ];
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final r in roles)
              ChoiceChip(
                label: Text(r.name),
                selected: r.key == selected,
                showCheckmark: false,
                labelStyle: CustomTypography.body.copyWith(
                  color: r.key == selected ? Colors.white : CustomColors.primary,
                ),
                selectedColor: CustomColors.primary,
                backgroundColor: CustomColors.surface,
                side: BorderSide(color: r.key == selected ? CustomColors.primary : CustomColors.borderField),
                onSelected: (_) => onChanged(r),
              ),
          ],
        );
      },
    );
  }
}

class _InviteSheet extends ConsumerStatefulWidget {
  const _InviteSheet();

  @override
  ConsumerState<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends ConsumerState<_InviteSheet> with _Saving {
  final _email = TextEditingController();
  CompanyRole? _role;
  List<PropertyOption> _properties = const [];
  var _chosen = <String>{};

  @override
  void initState() {
    super.initState();
    _loadProperties();
  }

  /// Sin propiedades todavía (empresa nueva) no se pregunta nada: se asignan
  /// después desde la ficha de cada una.
  Future<void> _loadProperties() async {
    if (!ref.read(myPermissionsProvider).contains('properties.read')) return;
    try {
      final list = await ref.read(ticketsRepositoryProvider).properties();
      if (mounted) setState(() => _properties = list);
    } on Object {
      // La invitación sirve igual sin propiedades.
    }
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final email = _email.text.trim();
    final role = _role;
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(email)) {
      setState(() => error = 'Revisa el correo: falta algo como nombre@empresa.com.');
      return;
    }
    if (role == null) {
      setState(() => error = 'Elige el rol que va a tener.');
      return;
    }
    await save(
      (repo) => repo.invite(email: email, roleKey: role.key, propertyIds: role.scoped ? _chosen : const {}),
      'Invitación enviada.',
    );
  }

  @override
  Widget build(BuildContext context) => SheetScaffold(
    title: 'Invitar a alguien',
    child: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Recibe un correo con un enlace para crear su contraseña. El enlace vence en 7 días.',
            style: CustomTypography.body,
          ),
          const SizedBox(height: 18),
          LabeledField(
            label: 'Correo',
            field: AppTextField(
              controller: _email,
              hintText: 'nombre@empresa.com',
              prefixIcon: CustomIcons.email,
              keyboardType: TextInputType.emailAddress,
            ),
          ),
          const SizedBox(height: 18),
          Text('ROL', style: CustomTypography.label),
          const SizedBox(height: 8),
          _RolePicker(selected: _role?.key, onChanged: (r) => setState(() => _role = r)),
          if (_role?.scoped ?? false) ...[
            const SizedBox(height: 18),
            Text('PROPIEDADES QUE VERÁ', style: CustomTypography.label),
            const SizedBox(height: 4),
            if (_properties.isEmpty)
              Text(
                'Este rol solo ve las propiedades que le asignes. Lo haces en la ficha de cada propiedad, en la web.',
                style: CustomTypography.bodySmall,
              )
            else
              FilterChips<String>(
                padding: EdgeInsets.zero,
                multiple: true,
                options: [for (final p in _properties) FilterOption(value: p.id, label: p.code)],
                selected: _chosen,
                onChanged: (ids) => setState(() => _chosen = ids),
              ),
          ],
          ...errorText,
          const SizedBox(height: 20),
          PrimaryButton(label: 'Enviar invitación', isLoading: saving, onPressed: saving ? null : _send),
        ],
      ),
    ),
  );
}

class _InvitationSheet extends ConsumerStatefulWidget {
  const _InvitationSheet({required this.invitation});

  final PendingInvitation invitation;

  @override
  ConsumerState<_InvitationSheet> createState() => _InvitationSheetState();
}

class _InvitationSheetState extends ConsumerState<_InvitationSheet> with _Saving {
  @override
  Widget build(BuildContext context) {
    final i = widget.invitation;
    return SheetScaffold(
      title: i.email,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            i.expired
                ? 'La invitación como ${i.roleName} venció. Envíala otra vez para darle un enlace nuevo.'
                : 'Todavía no acepta la invitación como ${i.roleName}. Pídele que revise también su correo no deseado.',
            style: CustomTypography.body,
          ),
          ...errorText,
          const SizedBox(height: 20),
          PrimaryButton(
            label: 'Enviar otra vez',
            isLoading: saving,
            onPressed: saving ? null : () => save((repo) => repo.resend(i.id), 'Invitación enviada.'),
          ),
          if (!i.expired) ...[
            const SizedBox(height: 4),
            TertiaryButton(
              label: 'Cancelar invitación',
              onPressed: saving ? null : () => save((repo) => repo.cancel(i.id), 'Invitación cancelada.'),
            ),
          ],
        ],
      ),
    );
  }
}

class _PersonSheet extends ConsumerStatefulWidget {
  const _PersonSheet({required this.person});

  final Person person;

  @override
  ConsumerState<_PersonSheet> createState() => _PersonSheetState();
}

class _PersonSheetState extends ConsumerState<_PersonSheet> with _Saving {
  late var _role = widget.person.roleKey;

  Future<void> _toggle() async {
    final p = widget.person;
    if (!p.suspended) {
      final ok = await showConfirmSheet(
        context,
        title: 'Suspender a ${p.fullName}',
        message: 'Se cierra su sesión y no podrá entrar hasta que lo reactives. No se borra nada de lo que hizo.',
        confirmLabel: 'Suspender',
        destructive: true,
      );
      if (!ok) return;
    }
    await save(
      (repo) => repo.setSuspended(p.id, suspended: !p.suspended),
      p.suspended ? 'Ya puede entrar otra vez.' : 'Acceso suspendido.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.person;
    return SheetScaffold(
      title: p.fullName,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(p.email, style: CustomTypography.body),
            const SizedBox(height: 18),
            Text('ROL', style: CustomTypography.label),
            const SizedBox(height: 8),
            _RolePicker(selected: _role, onChanged: (r) => setState(() => _role = r.key)),
            ...errorText,
            const SizedBox(height: 20),
            PrimaryButton(
              label: 'Guardar rol',
              isLoading: saving,
              onPressed: saving || _role == p.roleKey
                  ? null
                  : () => save((repo) => repo.changeRole(p.id, _role), 'Rol cambiado.'),
            ),
            const SizedBox(height: 4),
            TertiaryButton(
              label: p.suspended ? 'Reactivar acceso' : 'Suspender acceso',
              onPressed: saving ? null : _toggle,
            ),
          ],
        ),
      ),
    );
  }
}
