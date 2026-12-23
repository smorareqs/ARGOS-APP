import 'package:argos_app/core/utils/toast.dart';
import 'package:argos_app/features/settings/data/settings_repository.dart';
import 'package:argos_app/features/settings/models/brand_presets.dart';
import 'package:argos_app/features/settings/presentation/providers/settings_providers.dart';
import 'package:argos_app/features/settings/presentation/widgets/brand_preview.dart';
import 'package:argos_app/features/settings/presentation/widgets/color_sheet.dart';
import 'package:argos_app/features/settings/presentation/widgets/settings_load.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Colores de la app para toda la empresa: una combinación lista o los
/// propios, con vista previa.
class AppearancePage extends ConsumerStatefulWidget {
  const AppearancePage({super.key});

  @override
  ConsumerState<AppearancePage> createState() => _AppearancePageState();
}

class _AppearancePageState extends ConsumerState<AppearancePage> {
  /// Lo elegido y sin guardar: `(null,)` son los de ARGOS.
  (BrandPalette?,)? _draft;
  var _saving = false;

  Future<void> _save(BrandPalette? palette) async {
    setState(() => _saving = true);
    try {
      await ref
          .read(settingsRepositoryProvider)
          .save(palette == null ? {'remove_brand': true} : {'brand': palette.toJson()});
      final _ = await ref.refresh(companyConfigProvider.future);
      if (!mounted) return;
      setState(() => _draft = null);
      showToast(context, 'Colores guardados. El equipo los ve al instante.');
      await refreshAfterSettings(ref);
    } catch (e) {
      if (mounted) showToast(context, errorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _edit(BrandPart part, BrandPalette from) async {
    final color = await showColorSheet(context, part: part, initial: part.of(from));
    if (color != null && mounted) setState(() => _draft = (part.set(from, color),));
  }

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(companyConfigProvider);
    final saved = value.valueOrNull?.brand;
    final draft = _draft;
    final chosen = draft == null ? saved : draft.$1;
    final dirty = value.hasValue && chosen != saved;
    // Editar un color parte de lo elegido. Los botones de ARGOS llevan texto
    // blanco sobre dorado: como marca propia no pasarían la regla.
    final base = chosen ?? BrandPart.action.set(BrandPalette.argos, BrandPalette.argos.primary);
    final valid = chosen == null || BrandPart.values.every((p) => p.problem(p.of(chosen)) == null);

    return FormScaffold(
      title: 'Colores de la app',
      subtitle: 'Cambian en la app y en la web para todo el equipo.',
      onBack: () => context.pop(),
      footer: !value.hasValue
          ? null
          : PrimaryButton(
              label: 'Guardar',
              isLoading: _saving,
              onPressed: dirty && valid && !_saving ? () => _save(chosen) : null,
            ),
      children: [
        SettingsLoad(
          value: value,
          onRetry: () => ref.invalidate(companyConfigProvider),
          data: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BrandPreview(palette: chosen),
              const SizedBox(height: 24),
              const SectionHeader(title: 'Combinaciones'),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, box) => Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final preset in brandPresets)
                      SizedBox(
                        width: (box.maxWidth - 10) / 2,
                        child: _PresetCard(
                          preset: preset,
                          selected: chosen == preset.palette,
                          onTap: _saving ? null : () => setState(() => _draft = (preset.palette,)),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const SectionHeader(title: 'Tus propios colores'),
              const SizedBox(height: 12),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (final part in BrandPart.values)
                      AppListTile(
                        leading: _Swatch(color: part.of(base)),
                        title: part.label,
                        subtitle: part.detail,
                        onTap: _saving ? null : () => _edit(part, base),
                        trailing: Text(BrandPalette.hexOf(part.of(base)), style: CustomTypography.bodySmall),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'El verde, el amarillo y el rojo de los avisos no cambian: significan lo mismo en todas las empresas. '
                'El logo se sube desde la web.',
                style: CustomTypography.bodySmall.copyWith(height: 1.5),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color, this.size = 32});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: CustomColors.borderField),
    ),
  );
}

class _PresetCard extends StatelessWidget {
  const _PresetCard({required this.preset, required this.selected, required this.onTap});

  final BrandPreset preset;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = preset.palette ?? BrandPalette.argos;
    return Semantics(
      button: true,
      selected: selected,
      label: preset.name,
      excludeSemantics: true,
      child: Material(
        color: CustomColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CustomDimensions.radiusField),
          side: BorderSide(
            color: selected ? CustomColors.primary : CustomColors.borderField,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    for (final part in BrandPart.values) ...[
                      _Swatch(color: part.of(p), size: 22),
                      const SizedBox(width: 4),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  preset.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CustomTypography.verdana(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: CustomColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
