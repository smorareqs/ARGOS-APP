import 'package:argos_app/features/tasks/models/task_team.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

IconData photoRuleIcon(PhotoRule rule) => switch (rule) {
  PhotoRule.none => Icons.no_photography_outlined,
  PhotoRule.single => CustomIcons.camera,
  PhotoRule.beforeAfter => CustomIcons.compare,
};

/// Editor del checklist por áreas: cada punto dice si pide foto, foto de
/// antes y después, o nada. Tocar un punto lo edita.
class ChecklistEditor extends StatelessWidget {
  const ChecklistEditor({super.key, required this.items, required this.onChanged});

  final List<DraftItem> items;
  final ValueChanged<List<DraftItem>> onChanged;

  Future<void> _edit(BuildContext context, int index) async {
    final result = await showArgosSheet<_Edited>(
      context,
      builder: (_) => _ItemSheet(item: items[index], sections: sectionsOf(items)),
    );
    if (result == null) return;
    final item = result.item;
    final next = [...items]..removeAt(index);
    // Sin cambiar de área conserva su lugar.
    if (item != null) item.section == items[index].section ? next.insert(index, item) : _insert(next, item);
    onChanged(next);
  }

  Future<void> _add(BuildContext context, [String? section]) async {
    final result = await showArgosSheet<_Edited>(
      context,
      builder: (_) => _ItemSheet(section: section, sections: sectionsOf(items)),
    );
    if (result?.item == null) return;
    final next = [...items];
    _insert(next, result!.item!);
    onChanged(next);
  }

  /// Al final de su área, para que las áreas queden juntas.
  static void _insert(List<DraftItem> list, DraftItem item) {
    final last = list.lastIndexWhere((i) => i.section == item.section);
    last < 0 ? list.add(item) : list.insert(last + 1, item);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final section in sectionsOf(items)) ...[
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 4, 0),
                  child: Row(
                    children: [
                      Expanded(child: Text(section, style: CustomTypography.cardTitle)),
                      IconButton(
                        tooltip: 'Agregar punto en $section',
                        icon: Icon(CustomIcons.add, color: CustomColors.primary),
                        onPressed: () => _add(context, section),
                      ),
                    ],
                  ),
                ),
                for (final (index, item) in items.indexed)
                  if (item.section == section)
                    InkWell(
                      onTap: () => _edit(context, index),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                        child: Row(
                          children: [
                            Expanded(child: Text(item.text, style: CustomTypography.body)),
                            const SizedBox(width: 12),
                            PhotoRuleTag(rule: item.photo),
                          ],
                        ),
                      ),
                    ),
                const SizedBox(height: 6),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        SecondaryButton(
          label: items.isEmpty ? 'Agregar el primer punto' : 'Agregar punto',
          onPressed: () => _add(context),
        ),
      ],
    );
  }
}

/// Etiqueta de la foto que pide un punto.
class PhotoRuleTag extends StatelessWidget {
  const PhotoRuleTag({super.key, required this.rule});

  final PhotoRule rule;

  @override
  Widget build(BuildContext context) {
    final on = rule != PhotoRule.none;
    final color = on ? CustomColors.primary : CustomColors.textMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: on ? CustomColors.tealWashed : CustomColors.neutralSoft,
        borderRadius: BorderRadius.circular(CustomDimensions.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(photoRuleIcon(rule), size: 14, color: color),
          const SizedBox(width: 5),
          Text(rule.label, style: CustomTypography.verdana(fontSize: 11, color: color)),
        ],
      ),
    );
  }
}

/// Lo que devuelve la hoja: el punto, o null si se quitó.
class _Edited {
  const _Edited(this.item);
  final DraftItem? item;
}

class _ItemSheet extends StatefulWidget {
  const _ItemSheet({this.item, this.section, required this.sections});

  final DraftItem? item;
  final String? section;
  final List<String> sections;

  @override
  State<_ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<_ItemSheet> {
  late final _text = TextEditingController(text: widget.item?.text);
  late final _section = TextEditingController(text: widget.item?.section ?? widget.section);
  late var _photo = widget.item?.photo ?? PhotoRule.none;

  @override
  void dispose() {
    _text.dispose();
    _section.dispose();
    super.dispose();
  }

  void _save() {
    final typed = _section.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    // "baño" y "Baño" son la misma área.
    final section = widget.sections.where((s) => s.toLowerCase() == typed.toLowerCase()).firstOrNull ?? typed;
    Navigator.of(context).pop(
      _Edited(DraftItem(section: section, text: _text.text.trim().replaceAll(RegExp(r'\s+'), ' '), photo: _photo)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ready = _text.text.trim().isNotEmpty && _section.text.trim().isNotEmpty;
    return SheetScaffold(
      title: widget.item == null ? 'Nuevo punto' : 'Editar punto',
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LabeledField(
              label: 'Qué hay que hacer',
              field: AppTextField(
                controller: _text,
                hintText: 'Ej.: Limpiar cama',
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(height: 18),
            LabeledField(
              label: 'Área',
              field: AppTextField(
                controller: _section,
                hintText: 'Ej.: Habitación, Baño, Cocina',
                onChanged: (_) => setState(() {}),
              ),
            ),
            if (widget.sections.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final s in widget.sections)
                    ChoiceChip(
                      label: Text(s),
                      selected: _section.text.trim() == s,
                      onSelected: (_) => setState(() => _section.text = s),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 18),
            Text('FOTOS', style: CustomTypography.label),
            const SizedBox(height: 4),
            for (final rule in PhotoRule.values)
              AppListTile(
                icon: photoRuleIcon(rule),
                title: rule.label,
                subtitle: rule.help,
                trailing: Icon(
                  _photo == rule ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: _photo == rule ? CustomColors.primary : CustomColors.textMuted,
                ),
                onTap: () => setState(() => _photo = rule),
              ),
            const SizedBox(height: 16),
            PrimaryButton(label: 'Guardar punto', onPressed: ready ? _save : null),
            if (widget.item != null)
              TertiaryButton(
                label: 'Quitar punto',
                onPressed: () => Navigator.of(context).pop(const _Edited(null)),
              ),
          ],
        ),
      ),
    );
  }
}
