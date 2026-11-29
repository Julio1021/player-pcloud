// Visual do app: escuro, "cinema", com destaque em degradê violeta → magenta
// e um toque de ciano. Fontes: Bricolage (títulos) e Jakarta (texto).
import 'package:flutter/material.dart';

class Cor {
  static const fundo = Color(0xFF07070D);
  static const fundo2 = Color(0xFF0E0F18);
  static const cartao = Color(0xFF14151F);
  static const cartao2 = Color(0xFF1B1D2A);
  static const borda = Color(0x14FFFFFF);
  static const texto = Color(0xFFF3F3F8);
  static const texto2 = Color(0xFFA6A8BC);
  static const texto3 = Color(0xFF6C6F86);
  static const violeta = Color(0xFF7C6CFF);
  static const magenta = Color(0xFFC45BFF);
  static const ciano = Color(0xFF3FD5FF);
  static const verde = Color(0xFF3EE6A0);
  static const ambar = Color(0xFFFFB547);
  static const erro = Color(0xFFFF6B81);

  static const degrade = LinearGradient(
    colors: [violeta, magenta],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const degradeCiano = LinearGradient(
    colors: [ciano, violeta],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Cores para as capas das pastas (cada curso ganha uma, pelo nome).
  static const capas = [
    [Color(0xFF7C6CFF), Color(0xFFC45BFF)],
    [Color(0xFF3FD5FF), Color(0xFF5B6CFF)],
    [Color(0xFFFF7A59), Color(0xFFFF3D8B)],
    [Color(0xFF3EE6A0), Color(0xFF1FA2FF)],
    [Color(0xFFFFB547), Color(0xFFFF6B3D)],
    [Color(0xFFB06CFF), Color(0xFF3FD5FF)],
    [Color(0xFFFF5EA8), Color(0xFF8B5CFF)],
    [Color(0xFF20C9A6), Color(0xFF7C6CFF)],
  ];

  static List<Color> capa(String nome) {
    var h = 0;
    for (final c in nome.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return capas[h % capas.length];
  }
}

class Txt {
  static const titulo = TextStyle(fontFamily: 'Bricolage', fontWeight: FontWeight.w800, fontSize: 28, color: Cor.texto, height: 1.1, letterSpacing: -0.5);
  static const tituloM = TextStyle(fontFamily: 'Bricolage', fontWeight: FontWeight.w700, fontSize: 20, color: Cor.texto, height: 1.15, letterSpacing: -0.2);
  static const secao = TextStyle(fontFamily: 'Bricolage', fontWeight: FontWeight.w700, fontSize: 18, color: Cor.texto, letterSpacing: -0.2);
  static const corpo = TextStyle(fontFamily: 'Jakarta', fontWeight: FontWeight.w500, fontSize: 14.5, color: Cor.texto, height: 1.35);
  static const corpoForte = TextStyle(fontFamily: 'Jakarta', fontWeight: FontWeight.w700, fontSize: 14.5, color: Cor.texto, height: 1.3);
  static const legenda = TextStyle(fontFamily: 'Jakarta', fontWeight: FontWeight.w500, fontSize: 12.5, color: Cor.texto2, height: 1.3);
  static const mini = TextStyle(fontFamily: 'Jakarta', fontWeight: FontWeight.w700, fontSize: 11, color: Cor.texto2, letterSpacing: 0.3);
}

ThemeData temaApp() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: 'Jakarta',
    scaffoldBackgroundColor: Cor.fundo,
    colorScheme: const ColorScheme.dark(
      primary: Cor.violeta,
      secondary: Cor.magenta,
      tertiary: Cor.ciano,
      surface: Cor.cartao,
      onSurface: Cor.texto,
      error: Cor.erro,
    ),
  );
  return base.copyWith(
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: Cor.texto,
      titleTextStyle: Txt.tituloM,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Cor.fundo2,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: Cor.texto3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Cor.cartao2,
      contentTextStyle: Txt.corpo,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : Cor.texto2),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Cor.violeta : Cor.cartao2),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Cor.cartao,
      hintStyle: Txt.corpo.copyWith(color: Cor.texto3),
      labelStyle: Txt.corpo.copyWith(color: Cor.texto2),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: Cor.borda)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: Cor.borda)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: Cor.violeta, width: 1.4)),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: Cor.violeta),
    dividerColor: Cor.borda,
  );
}

/// "12:03" ou "1:02:03".
String tempo(Duration d) {
  if (d.isNegative) d = Duration.zero;
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  String dois(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${dois(m)}:${dois(s)}' : '${d.inMinutes}:${dois(s)}';
}

/// "45 min", "1h 20min".
String duracaoCurta(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60;
  if (h > 0) return m > 0 ? '${h}h ${m}min' : '${h}h';
  if (d.inMinutes > 0) return '${d.inMinutes} min';
  return '${d.inSeconds} s';
}
