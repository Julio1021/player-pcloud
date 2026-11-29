// Notificação de mídia e controles da tela de bloqueio / fone de ouvido.
// Mantém o app tocando com a tela apagada ou em outro app (serviço em primeiro plano).
import 'dart:ui' show Color;

import 'package:audio_service/audio_service.dart';

class Servico extends BaseAudioHandler with SeekHandler {
  Future<void> Function()? aoTocar, aoPausar, aoProxima, aoAnterior, aoParar;
  Future<void> Function(Duration)? aoIr;
  Future<void> Function(int segundos)? aoPular;
  Future<void> Function(double)? aoVelocidade;

  @override
  Future<void> play() async => aoTocar?.call();
  @override
  Future<void> pause() async => aoPausar?.call();
  @override
  Future<void> seek(Duration position) async => aoIr?.call(position);
  @override
  Future<void> skipToNext() async => aoProxima?.call();
  @override
  Future<void> skipToPrevious() async => aoAnterior?.call();
  @override
  Future<void> fastForward() async => aoPular?.call(10);
  @override
  Future<void> rewind() async => aoPular?.call(-10);
  @override
  Future<void> setSpeed(double speed) async => aoVelocidade?.call(speed);
  @override
  Future<void> stop() async {
    await aoParar?.call();
    await super.stop();
  }

  /// O app foi fechado na lista de recentes: para de tocar.
  @override
  Future<void> onTaskRemoved() async => stop();

  void estado({
    required bool tocando,
    required bool carregando,
    required Duration posicao,
    required Duration buffer,
    required double velocidade,
    required bool temProxima,
    required bool temAnterior,
    bool fim = false,
  }) {
    playbackState.add(playbackState.value.copyWith(
      controls: [
        if (temAnterior) MediaControl.skipToPrevious,
        MediaControl.rewind,
        tocando ? MediaControl.pause : MediaControl.play,
        MediaControl.fastForward,
        if (temProxima) MediaControl.skipToNext,
      ],
      systemActions: const {MediaAction.seek, MediaAction.seekForward, MediaAction.seekBackward, MediaAction.setSpeed},
      androidCompactActionIndices: [temAnterior ? 1 : 0, temAnterior ? 2 : 1, temAnterior ? 3 : 2],
      processingState: fim
          ? AudioProcessingState.completed
          : carregando
              ? AudioProcessingState.buffering
              : AudioProcessingState.ready,
      playing: tocando,
      updatePosition: posicao,
      bufferedPosition: buffer,
      speed: velocidade,
    ));
  }

  void parado() {
    playbackState.add(playbackState.value.copyWith(
      controls: const [],
      processingState: AudioProcessingState.idle,
      playing: false,
    ));
    mediaItem.add(null);
  }
}

Servico? servico;

Future<void> iniciarServico() async {
  try {
    servico = await AudioService.init(
      builder: Servico.new,
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'br.com.julio.aulas.reproducao',
        androidNotificationChannelName: 'Reprodução das aulas',
        androidNotificationChannelDescription: 'Controles da aula tocando',
        androidNotificationOngoing: false,
        androidStopForegroundOnPause: false,
        androidResumeOnClick: true,
        androidNotificationClickStartsActivity: true,
        androidNotificationIcon: 'drawable/ic_notificacao',
        notificationColor: Color(0xFF7C6CFF),
        artDownscaleWidth: 320,
        artDownscaleHeight: 180,
        fastForwardInterval: Duration(seconds: 10),
        rewindInterval: Duration(seconds: 10),
      ),
    );
  } catch (_) {
    servico = null; // sem notificação, o app continua funcionando
  }
}
