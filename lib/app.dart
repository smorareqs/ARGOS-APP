import 'dart:async';

import 'package:argos_app/core/outbox/outbox_providers.dart';
import 'package:argos_app/core/push/push_providers.dart';
import 'package:argos_app/core/realtime/realtime_providers.dart';
import 'package:argos_app/core/router/app_links.dart';
import 'package:argos_app/core/router/app_router.dart';
import 'package:argos_app/core/sound/notice_sound.dart';
import 'package:argos_app/core/theme/app_theme.dart';
import 'package:argos_app/features/auth/presentation/providers/session_sync.dart';
import 'package:argos_app/features/notifications/models/app_notification.dart';
import 'package:argos_app/features/notifications/presentation/providers/inbox_controller.dart';
import 'package:argos_app/features/uploads/presentation/providers/upload_providers.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Para mostrar avisos que llegan mientras la app está abierta.
final appMessengerKey = GlobalKey<ScaffoldMessengerState>();

class ArgosApp extends ConsumerStatefulWidget {
  const ArgosApp({super.key});

  @override
  ConsumerState<ArgosApp> createState() => _ArgosAppState();
}

class _ArgosAppState extends ConsumerState<ArgosApp> {
  StreamSubscription<AppNotification>? _arrivals;

  @override
  void initState() {
    super.initState();
    _arrivals = ref.read(inboxProvider.notifier).arrivals.listen(_show);
    CustomColors.applyBrand(ref.read(activeBrandProvider));
    ref.listenManual(activeBrandProvider, (_, brand) => _repaint(brand));
  }

  /// Los colores no llegan por `Theme`, así que al cambiar la marca hay que
  /// volver a construir todo lo que está en pantalla, también los `const`.
  void _repaint(BrandPalette? brand) {
    if (!CustomColors.applyBrand(brand) || !mounted) return;
    void rebuild(Element element) {
      element
        ..markNeedsBuild()
        ..visitChildren(rebuild);
    }

    rebuild(context as Element);
  }

  @override
  void dispose() {
    _arrivals?.cancel();
    super.dispose();
  }

  void _show(AppNotification n) {
    final route = n.appRoute;
    final messenger = appMessengerKey.currentState;
    if (messenger == null) return;
    final canOpen = route != null && isAppRouteAvailable(route);
    void open() {
      messenger.hideCurrentSnackBar();
      ref.read(inboxProvider.notifier).markRead(n.id);
      ref.read(appRouterProvider).push(route == '/alerts' ? '/notifications' : route!);
    }

    unawaited(ref.read(noticeSoundPlayerProvider).play(ref.read(activeNoticeSoundProvider)));
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 5),
          backgroundColor: CustomColors.surface,
          elevation: 8,
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(CustomDimensions.radiusCard),
            side: BorderSide(color: CustomColors.border),
          ),
          content: _ArrivalCard(notification: n, onOpen: canOpen ? open : null),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    // Cola de subida de fotos activa mientras la app está abierta.
    ref.watch(uploadQueueRunnerProvider);
    // Cambios hechos sin conexión (checklist, inicio, cierre…).
    ref.watch(outboxRunnerProvider);
    // Avisos al instante (WebSocket) y push del teléfono.
    ref.watch(realtimeRunnerProvider);
    ref.watch(pushRunnerProvider);
    // Permisos, colores y sonido que cambia el administrador.
    ref.watch(sessionSyncProvider);

    return MaterialApp.router(
      title: 'ARGOS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      scaffoldMessengerKey: appMessengerKey,
      routerConfig: router,
      // Tocar fuera de un campo cierra el teclado (el teclado numérico de
      // iPhone no trae botón para ocultarse).
      builder: (context, child) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: child,
      ),
    );
  }
}

/// Aviso que llega con la app abierta: tarjeta clara con el estilo de ARGOS.
class _ArrivalCard extends StatelessWidget {
  const _ArrivalCard({required this.notification, this.onOpen});

  final AppNotification notification;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final n = notification;
    return InkWell(
      onTap: onOpen,
      borderRadius: BorderRadius.circular(CustomDimensions.radiusCard),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: CustomColors.tealWashed, shape: BoxShape.circle),
              child: Icon(n.icon, size: 20, color: CustomColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(n.title, style: CustomTypography.cardTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (n.body.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      n.body,
                      style: CustomTypography.bodySmall.copyWith(color: CustomColors.textBody, height: 1.35),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            if (onOpen != null) ...[
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: CustomColors.primary,
                  borderRadius: BorderRadius.circular(CustomDimensions.radiusPill),
                ),
                child: Text(
                  'Ver',
                  style: CustomTypography.verdana(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: CustomColors.onPrimary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
