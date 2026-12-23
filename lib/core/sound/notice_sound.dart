import 'package:argos_app/features/auth/presentation/providers/auth_state.dart';
import 'package:argos_app/features/auth/presentation/providers/session_controller.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Sonidos de los avisos (fase08.md §3). Las claves son las del backend
/// (`internal/core/sound`); los archivos están en `res/raw` (Android) y en
/// `Runner/Sounds` (iOS).
enum NoticeSound {
  argos('ARGOS', 'El sonido propio de la app', CustomIcons.notifications),
  brisa('Brisa', 'Suave, sube poco a poco', CustomIcons.notifications),
  campana('Campana', 'Una campanada clara', CustomIcons.notifications),
  gota('Gota', 'Corto y discreto', CustomIcons.notifications),
  system('El del teléfono', 'El que cada persona tenga en su teléfono', CustomIcons.phoneAndroid),
  silent('Sin sonido', 'El aviso aparece, pero no suena', CustomIcons.muted);

  const NoticeSound(this.label, this.detail, this.icon);

  final String label;
  final String detail;
  final IconData icon;

  /// Una clave que esta versión de la app no conoce suena como ARGOS.
  static NoticeSound of(String? key) => values.asNameMap()[key] ?? argos;
}

/// Reproduce un sonido de aviso con el volumen de avisos del teléfono (no
/// suena si está en silencio).
class NoticeSoundPlayer {
  const NoticeSoundPlayer();

  static const _channel = MethodChannel('argos/sound');

  Future<void> play(NoticeSound sound) async {
    if (sound == NoticeSound.silent) return;
    try {
      await _channel.invokeMethod<void>('play', sound.name);
    } on MissingPluginException {
      // En las pruebas no hay teléfono que suene.
    } on PlatformException {
      // Un aviso sin sonido no debe interrumpir nada.
    }
  }
}

final noticeSoundPlayerProvider = Provider<NoticeSoundPlayer>((_) => const NoticeSoundPlayer());

/// El sonido que le toca a quien tiene la sesión abierta.
final activeNoticeSoundProvider = Provider<NoticeSound>((ref) {
  final auth = ref.watch(sessionControllerProvider);
  return auth is AuthSignedIn ? NoticeSound.of(auth.session.tenant.sound) : NoticeSound.argos;
});
