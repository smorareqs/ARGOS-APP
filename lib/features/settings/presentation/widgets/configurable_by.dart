import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/settings/data/settings_repository.dart';
import 'package:argos_app/features/settings/models/company_config.dart';
import 'package:argos_app/features/settings/models/permission_catalog.dart';
import 'package:argos_app/features/settings/presentation/providers/settings_providers.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// "Lo puede cambiar: Administrador, Supervisor". Quien edita roles lo toca
/// para dárselo a otros; los demás solo lo leen.
class ConfigurableBy extends ConsumerWidget {
  const ConfigurableBy({super.key, required this.permission, required this.title});

  final String permission;

  /// Qué se configura, para el título de la hoja.
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roles = ref.watch(companyRolesProvider).valueOrNull;
    if (roles == null) return const SizedBox.shrink();
    final names = [
      for (final r in roles)
        if (r.permissions.contains(permission)) r.name,
    ];
    final canEdit = ref.watch(myPermissionsProvider).contains('roles.manage');

    final content = Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      child: Row(
        children: [
          Icon(CustomIcons.team, size: 18, color: CustomColors.tealMuted),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                text: 'Lo puede cambiar: ',
                children: [
                  TextSpan(
                    text: names.join(', '),
                    style: TextStyle(fontWeight: FontWeight.bold, color: CustomColors.primary),
                  ),
                ],
              ),
              style: CustomTypography.bodySmall.copyWith(color: CustomColors.textBody, height: 1.4),
            ),
          ),
          if (canEdit) ...[
            const SizedBox(width: 8),
            Text(
              'Cambiar',
              style: CustomTypography.verdana(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: CustomColors.action,
              ),
            ),
          ],
        ],
      ),
    );
    if (!canEdit) return content;
    return InkWell(
      onTap: () => showArgosSheet<void>(
        context,
        builder: (_) => _WhoSheet(permission: permission, title: title),
      ),
      child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 48), child: content),
    );
  }
}

/// Los roles con un interruptor: encendido = puede cambiar esto.
class _WhoSheet extends ConsumerStatefulWidget {
  const _WhoSheet({required this.permission, required this.title});

  final String permission;
  final String title;

  @override
  ConsumerState<_WhoSheet> createState() => _WhoSheetState();
}

class _WhoSheetState extends ConsumerState<_WhoSheet> {
  /// Rol que se está guardando.
  String? _saving;
  String? _error;

  Future<void> _set(CompanyRole role, bool on) async {
    setState(() {
      _saving = role.id;
      _error = null;
    });
    try {
      await ref
          .read(settingsRepositoryProvider)
          .setPermissions(
            role.id,
            on ? {...role.permissions, widget.permission} : ({...role.permissions}..remove(widget.permission)),
          );
      final _ = await ref.refresh(companyRolesProvider.future);
      if (mounted) await refreshAfterSettings(ref);
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final roles = ref.watch(companyRolesProvider).valueOrNull ?? const [];
    final grantable = canGrant(ref.watch(myPermissionsProvider), widget.permission);
    return SheetScaffold(
      title: widget.title,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Enciende los roles que también lo pueden cambiar.', style: CustomTypography.body),
            const SizedBox(height: 12),
            for (final role in roles)
              if (!role.isGuest)
                AppListTile(
                  title: role.name,
                  subtitle: role.isAdmin ? 'Siempre puede' : null,
                  trailing: _saving == role.id
                      ? const SizedBox(
                          width: 60,
                          child: Center(child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))),
                        )
                      : AppToggle(
                          value: role.permissions.contains(widget.permission),
                          semanticLabel: role.name,
                          onChanged: role.editable && _saving == null && grantable ? (on) => _set(role, on) : null,
                        ),
                ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: CustomTypography.bodySmall.copyWith(color: CustomColors.error)),
              ),
          ],
        ),
      ),
    );
  }
}
