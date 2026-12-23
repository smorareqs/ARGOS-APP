import 'package:argos_app/features/settings/models/brand_presets.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

/// Elige un color con tres controles o escribiendo su código. Devuelve el
/// color, o null si se cierra.
Future<Color?> showColorSheet(BuildContext context, {required BrandPart part, required Color initial}) =>
    showArgosSheet<Color>(context, builder: (_) => _ColorSheet(part: part, initial: initial));

class _ColorSheet extends StatefulWidget {
  const _ColorSheet({required this.part, required this.initial});

  final BrandPart part;
  final Color initial;

  @override
  State<_ColorSheet> createState() => _ColorSheetState();
}

class _ColorSheetState extends State<_ColorSheet> {
  late HSVColor _hsv = HSVColor.fromColor(widget.initial);
  late final _hex = TextEditingController(text: BrandPalette.hexOf(widget.initial));
  var _validHex = true;

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _slide(HSVColor next) => setState(() {
    _hsv = next;
    _hex.text = BrandPalette.hexOf(next.toColor());
    _validHex = true;
  });

  void _type(String value) {
    final color = BrandPalette.parseHex(value);
    setState(() {
      _validHex = color != null;
      if (color != null) _hsv = HSVColor.fromColor(color);
    });
  }

  @override
  Widget build(BuildContext context) {
    final color = _hsv.toColor();
    final problem = _validHex ? widget.part.problem(color) : 'Escribe seis letras o números, como #12304E.';
    return SheetScaffold(
      title: widget.part.label,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.part.detail, style: CustomTypography.body),
            const SizedBox(height: 16),
            Container(
              height: 72,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(CustomDimensions.radiusField),
                border: Border.all(color: CustomColors.borderField),
              ),
            ),
            const SizedBox(height: 16),
            _Channel(
              label: 'Tono',
              value: _hsv.hue / 360,
              colors: [for (var h = 0; h <= 360; h += 60) HSVColor.fromAHSV(1, h % 360, 1, 1).toColor()],
              onChanged: (v) => _slide(_hsv.withHue((v * 360).clamp(0, 359.9))),
            ),
            _Channel(
              label: 'Intensidad',
              value: _hsv.saturation,
              colors: [_hsv.withSaturation(0).toColor(), _hsv.withSaturation(1).toColor()],
              onChanged: (v) => _slide(_hsv.withSaturation(v)),
            ),
            _Channel(
              label: 'Claridad',
              value: _hsv.value,
              colors: [Colors.black, _hsv.withValue(1).toColor()],
              onChanged: (v) => _slide(_hsv.withValue(v)),
            ),
            const SizedBox(height: 12),
            LabeledField(label: 'Código', field: AppTextField(controller: _hex, onChanged: _type)),
            SizedBox(
              height: 44,
              child: Align(
                alignment: Alignment.centerLeft,
                child: problem == null
                    ? null
                    : Text(problem, style: CustomTypography.bodySmall.copyWith(color: CustomColors.error)),
              ),
            ),
            PrimaryButton(
              label: 'Usar este color',
              onPressed: problem == null ? () => Navigator.of(context).pop(color) : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _Channel extends StatelessWidget {
  const _Channel({required this.label, required this.value, required this.colors, required this.onChanged});

  final String label;
  final double value;
  final List<Color> colors;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: CustomTypography.bodySmall),
      SizedBox(
        height: 44,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              height: 14,
              margin: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: colors),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: CustomColors.borderField),
              ),
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 14,
                activeTrackColor: Colors.transparent,
                inactiveTrackColor: Colors.transparent,
                thumbColor: Colors.white,
                overlayColor: CustomColors.primary.withValues(alpha: 0.08),
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 12, elevation: 3),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: Slider(
                value: value.clamp(0, 1),
                onChanged: onChanged,
                semanticFormatterCallback: (v) => '$label ${(v * 100).round()} por ciento',
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
