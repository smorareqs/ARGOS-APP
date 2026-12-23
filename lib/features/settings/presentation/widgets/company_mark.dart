import 'package:argos_app/features/auth/models/session.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

/// Logo de la empresa (o su nombre) con "Con tecnología de ARGOS", que va
/// siempre que se muestra la marca de la empresa (fase01.md §3.7).
class CompanyMark extends StatelessWidget {
  const CompanyMark({super.key, required this.tenant});

  final ActiveTenant tenant;

  static bool isBranded(ActiveTenant tenant) =>
      tenant.brand != null || tenant.wordmarkUrl != null || tenant.logoUrl != null;

  @override
  Widget build(BuildContext context) {
    final url = tenant.wordmarkUrl ?? tenant.logoUrl;
    final name = Text(
      tenant.name,
      style: CustomTypography.sectionTitle.copyWith(color: CustomColors.primary),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (url == null)
          name
        else
          Image.network(
            url,
            height: 36,
            alignment: Alignment.centerLeft,
            fit: BoxFit.contain,
            semanticLabel: tenant.name,
            // La URL firmada vence: sin logo, el nombre.
            errorBuilder: (_, _, _) => name,
          ),
        const SizedBox(height: 4),
        Text('Con tecnología de ARGOS', style: CustomTypography.bodySmall),
      ],
    );
  }
}
