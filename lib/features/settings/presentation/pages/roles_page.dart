import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/settings/data/settings_repository.dart';
import 'package:argos_app/features/settings/models/company_config.dart';
import 'package:argos_app/features/settings/models/permission_catalog.dart';
import 'package:argos_app/features/settings/models/role_templates.dart';
import 'package:argos_app/features/settings/presentation/providers/settings_providers.dart';
import 'package:argos_app/features/settings/presentation/widgets/settings_load.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Roles de la empresa: los del sistema (con permisos ajustables) y los que
/// creó la empresa.
class RolesPage extends ConsumerWidget {
  const RolesPage({super.key});

  Future<void> _create(BuildContext context, List<CompanyRole> roles) async {
    final id = await showArgosSheet<String>(context, builder: (_) => _NewRoleSheet(roles: roles));
    if (id != null && context.mounted) await context.push('/settings/roles/$id');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(companyRolesProvider);
    final roles = value.valueOrNull;
    return FormScaffold(
      title: 'Roles y permisos',
      subtitle: 'Toca un rol para elegir qué puede ver y hacer.',
      onBack: () => context.pop(),
      footer: roles == null
          ? null
          : SecondaryButton(label: 'Nuevo rol', onPressed: () => _create(context, roles)),
      children: [
        SettingsLoad(
          value: value,
          onRetry: () => ref.invalidate(companyRolesProvider),
          data: (roles) {
            final own = roles.where((r) => !r.isSystem).toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _RoleList(roles: roles.where((r) => r.isSystem && !r.isGuest).toList()),
                if (own.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  const SectionHeader(title: 'Creados por tu empresa'),
                  const SizedBox(height: 12),
                  _RoleList(roles: own),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _RoleList extends StatelessWidget {
  const _RoleList({required this.roles});

  final List<CompanyRole> roles;

  static String _people(CompanyRole r) => switch (r.members) {
    0 => 'Nadie lo tiene',
    1 => '1 persona',
    final n => '$n personas',
  };

  @override
  Widget build(BuildContext context) => AppCard(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (final (i, r) in roles.indexed) ...[
          if (i > 0) Divider(height: 1, color: CustomColors.divider),
          AppListTile(
            title: r.name,
            subtitle: [
              _people(r),
              if (r.isAdmin) 'puede todo' else if (r.customized) 'permisos ajustados',
            ].join(' · '),
            onTap: () => context.push('/settings/roles/${r.id}'),
          ),
        ],
      ],
    ),
  );
}

/// Un rol nuevo empieza con un puesto común o con los permisos de otro rol, y
/// luego se ajusta.
class _NewRoleSheet extends ConsumerStatefulWidget {
  const _NewRoleSheet({required this.roles});

  final List<CompanyRole> roles;

  @override
  ConsumerState<_NewRoleSheet> createState() => _NewRoleSheetState();
}

class _NewRoleSheetState extends ConsumerState<_NewRoleSheet> {
  final _name = TextEditingController();
  late final _bases = [
    ...roleTemplates,
    for (final r in widget.roles)
      if (!r.isAdmin && !r.isGuest) (name: r.name, permissions: r.permissions, scoped: r.scoped),
  ];
  late RoleTemplate _base = _bases.first;
  var _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = _name.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'Escribe un nombre de al menos 2 letras.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final mine = ref.read(myPermissionsProvider);
    try {
      final role = await ref
          .read(settingsRepositoryProvider)
          .createRole(
            name: name,
            permissions: _base.permissions.where((p) => canGrant(mine, p)).toSet(),
            scoped: _base.scoped,
          );
      ref.invalidate(companyRolesProvider);
      if (mounted) Navigator.of(context).pop(role.id);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = errorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => SheetScaffold(
    title: 'Nuevo rol',
    child: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LabeledField(
            label: 'Nombre',
            field: AppTextField(controller: _name, hintText: 'Ej. Encargado de parqueos'),
          ),
          const SizedBox(height: 20),
          Text('EMPIEZA CON LOS PERMISOS DE', style: CustomTypography.label),
          const SizedBox(height: 4),
          FilterChips<String>(
            padding: EdgeInsets.zero,
            options: [for (final r in _bases) FilterOption(value: r.name, label: r.name)],
            selected: {_base.name},
            onChanged: (names) {
              if (names.isEmpty) return;
              setState(() => _base = _bases.firstWhere((r) => r.name == names.first));
            },
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: CustomTypography.bodySmall.copyWith(color: CustomColors.error)),
          ],
          const SizedBox(height: 20),
          PrimaryButton(label: 'Crear rol', isLoading: _saving, onPressed: _saving ? null : _create),
        ],
      ),
    ),
  );
}
