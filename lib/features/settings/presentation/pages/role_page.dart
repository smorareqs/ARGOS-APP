import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/settings/data/settings_repository.dart';
import 'package:argos_app/features/settings/models/company_config.dart';
import 'package:argos_app/features/settings/models/permission_catalog.dart';
import 'package:argos_app/features/settings/presentation/providers/settings_providers.dart';
import 'package:argos_app/features/settings/presentation/widgets/settings_load.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Permisos de un rol, por módulo. Administrador siempre tiene todos.
class RolePage extends ConsumerStatefulWidget {
  const RolePage({super.key, required this.roleId});

  final String roleId;

  @override
  ConsumerState<RolePage> createState() => _RolePageState();
}

class _RolePageState extends ConsumerState<RolePage> {
  /// null = sin cambios sobre lo guardado.
  Set<String>? _draft;
  final _open = <String>{};
  var _saving = false;

  Future<void> _run(Future<void> Function(SettingsRepository repo) action, String done, {bool leave = false}) async {
    setState(() => _saving = true);
    try {
      await action(ref.read(settingsRepositoryProvider));
      if (!leave) {
        final _ = await ref.refresh(companyRolesProvider.future);
      }
      if (!mounted) return;
      setState(() => _draft = null);
      showToast(context, done);
      await refreshAfterSettings(ref);
      if (leave && mounted) {
        context.pop();
        ref.invalidate(companyRolesProvider);
      }
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _reset(CompanyRole role) async {
    final ok = await showConfirmSheet(
      context,
      title: 'Volver a los permisos de ARGOS',
      message: 'El rol ${role.name} queda con los permisos con los que venía. Se pierden los ajustes que le hicieron.',
      confirmLabel: 'Restablecer',
    );
    if (ok) await _run((repo) => repo.resetRole(role.id), 'Permisos restablecidos.');
  }

  Future<void> _delete(CompanyRole role) async {
    final ok = await showConfirmSheet(
      context,
      title: 'Borrar el rol ${role.name}',
      message: 'Nadie lo tiene asignado. Esta acción no se puede deshacer.',
      confirmLabel: 'Borrar',
      destructive: true,
    );
    if (ok) await _run((repo) => repo.deleteRole(role.id), 'Rol borrado.', leave: true);
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(companyRolesProvider);
    final role = value.valueOrNull?.where((r) => r.id == widget.roleId).firstOrNull;
    final mine = ref.watch(myPermissionsProvider);
    final permissions = _draft ?? role?.permissions ?? const <String>{};
    final dirty = role != null && !setEquals(permissions, role.permissions);

    void change(Iterable<String> keys, bool on) => setState(() {
      _draft = on ? {...permissions, ...keys} : ({...permissions}..removeAll(keys));
    });

    return FormScaffold(
      title: role?.name ?? 'Rol',
      subtitle: role == null
          ? null
          : role.isAdmin
          ? 'El administrador siempre puede todo, para que nadie se quede fuera de la configuración.'
          : role.scoped
          ? 'Solo ve sus propiedades asignadas o propias.'
          : null,
      onBack: () => context.pop(),
      footer: role == null || !role.editable
          ? null
          : PrimaryButton(
              label: permissions.isEmpty ? 'Elige al menos un permiso' : 'Guardar',
              isLoading: _saving,
              onPressed: dirty && permissions.isNotEmpty && !_saving
                  ? () => _run((repo) => repo.setPermissions(role.id, permissions), 'Permisos guardados.')
                  : null,
            ),
      children: [
        if (value.valueOrNull != null && role == null)
          const EmptyState(icon: CustomIcons.info, title: 'Ese rol ya no existe', message: 'Elige otro de la lista.')
        else
          SettingsLoad(
            value: value,
            onRetry: () => ref.invalidate(companyRolesProvider),
            data: (_) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final module in permissionModules)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ModuleCard(
                      module: module,
                      permissions: permissions,
                      open: _open.contains(module.name),
                      onToggleOpen: () => setState(
                        () => _open.contains(module.name) ? _open.remove(module.name) : _open.add(module.name),
                      ),
                      enabled: (p) => role!.editable && !_saving && canGrant(mine, p),
                      locked: (p) => role!.editable && !canGrant(mine, p),
                      onChanged: (p, on) => change([p], on),
                    ),
                  ),
                if (role!.customized) ...[
                  const SizedBox(height: 6),
                  TertiaryButton(
                    label: 'Volver a los permisos de ARGOS',
                    onPressed: _saving ? null : () => _reset(role),
                  ),
                ],
                if (!role.isSystem) ...[
                  const SizedBox(height: 6),
                  if (role.members == 0)
                    DangerButton(label: 'Borrar rol', onPressed: _saving ? null : () => _delete(role))
                  else
                    Text(
                      'Para borrarlo, primero cambia de rol a las personas que lo tienen.',
                      style: CustomTypography.bodySmall,
                    ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// Un módulo que se abre para ver sus permisos: "Tareas · 5 de 8".
class _ModuleCard extends StatelessWidget {
  const _ModuleCard({
    required this.module,
    required this.permissions,
    required this.open,
    required this.onToggleOpen,
    required this.enabled,
    required this.locked,
    required this.onChanged,
  });

  final PermissionModule module;
  final Set<String> permissions;
  final bool open;
  final VoidCallback onToggleOpen;
  final bool Function(String permission) enabled;
  final bool Function(String permission) locked;
  final void Function(String permission, bool on) onChanged;

  @override
  Widget build(BuildContext context) {
    final on = module.labels.keys.where(permissions.contains).length;
    final total = module.labels.length;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            expanded: open,
            child: AppListTile(
              title: module.name,
              subtitle: on == 0
                  ? 'Sin acceso'
                  : on == total
                  ? 'Acceso completo'
                  : '$on de $total permisos',
              onTap: onToggleOpen,
              trailing: AnimatedRotation(
                turns: open ? 0.5 : 0,
                duration: CustomMotion.resolve(context, CustomMotion.fast),
                child: Icon(CustomIcons.expand, color: CustomColors.textMuted),
              ),
            ),
          ),
          if (open) ...[
            Divider(height: 1, color: CustomColors.divider),
            for (final MapEntry(key: p, value: label) in module.labels.entries)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 8, 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label, style: CustomTypography.body.copyWith(fontSize: 13.5)),
                          if (locked(p))
                            Text('No lo puedes dar: tú no lo tienes', style: CustomTypography.bodySmall),
                        ],
                      ),
                    ),
                    AppToggle(
                      value: permissions.contains(p),
                      semanticLabel: label,
                      onChanged: enabled(p) ? (v) => onChanged(p, v) : null,
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }
}
