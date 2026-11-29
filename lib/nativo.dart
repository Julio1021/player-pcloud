// Ponte com o Android (MainActivity.kt): janela flutuante, brilho, volume,
// tipo de rede, abrir links e o retorno do login pelo site do pCloud.
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class Nativo {
  static const _c = MethodChannel('aulas/nativo');

  /// true enquanto o app está na janela flutuante (picture-in-picture).
  static final ValueNotifier<bool> naJanela = ValueNotifier(false);

  static bool _ouvindo = false;
  static void ouvir() {
    if (_ouvindo) return;
    _ouvindo = true;
    _c.setMethodCallHandler((call) async {
      if (call.method == 'pip') naJanela.value = call.arguments == true;
      return null;
    });
  }

  static Future<T?> _f<T>(String m, [Object? a]) async {
    if (kIsWeb) return null;
    try {
      return await _c.invokeMethod<T>(m, a);
    } catch (_) {
      return null;
    }
  }

  static Future<bool> abrir(Uri u) async => (await _f<bool>('openUrl', u.toString())) ?? false;
  static Future<String?> retornoLogin() => _f<String>('takeOAuthResult');

  /// "wifi", "mobile" ou "none".
  static Future<String> rede() async => (await _f<String>('network')) ?? 'wifi';

  /// Liga/desliga a entrada automática na janela flutuante ao sair do app.
  static Future<void> janelaAuto(bool ligado, double proporcao) =>
      _f('autoPip', {'on': ligado, 'w': (proporcao * 1000).round(), 'h': 1000});
  static Future<bool> entrarJanela(double proporcao) async =>
      (await _f<bool>('enterPip', {'w': (proporcao * 1000).round(), 'h': 1000})) ?? false;

  /// Brilho da tela só no app (0–1; -1 = o do sistema).
  static Future<double> brilho() async => (await _f<double>('getBrightness')) ?? 0.5;
  static Future<void> definirBrilho(double v) => _f('setBrightness', v);

  /// Volume de mídia (0–1).
  static Future<double> volume() async => (await _f<double>('getVolume')) ?? 0.5;
  static Future<void> definirVolume(double v) => _f('setVolume', v);

  static Future<void> telaLigada(bool v) => _f('keepScreenOn', v);

  /// Cookies que o navegador interno guardou para um endereço (inclusive os protegidos).
  static Future<String?> cookies(String url) => _f<String>('webCookies', url);
}
