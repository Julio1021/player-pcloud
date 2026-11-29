// Visual do app: escuro, "cinema", com destaque em degradê violeta → magenta
// e um toque de ciano. Fontes: Bricolage (títulos) e Jakarta (texto).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Paleta de um tema.
class Paleta {
  final bool claro;
  final Color fundo, fundo2, cartao, cartao2, borda, texto, texto2, texto3;
  final Color p1, p2, p3; // primária, secundária (degradê) e destaque
  final Color verde, ambar, erro;
  const Paleta({
    required this.claro,
    required this.fundo,
    required this.fundo2,
    required this.cartao,
    required this.cartao2,
    required this.borda,
    required this.texto,
    required this.texto2,
    required this.texto3,
    required this.p1,
    required this.p2,
    required this.p3,
    required this.verde,
    required this.ambar,
    required this.erro,
  });
}

/// "Menta": claro, verde-esmeralda com toque de azul-petróleo.
const paletaMenta = Paleta(
  claro: true,
  fundo: Color(0xFFF2F7F4),
  fundo2: Color(0xFFFFFFFF),
  cartao: Color(0xFFFFFFFF),
  cartao2: Color(0xFFE6F0EA),
  borda: Color(0x1A0F3B2A),
  texto: Color(0xFF0D1F17),
  texto2: Color(0xFF4A6157),
  texto3: Color(0xFF8A9C94),
  p1: Color(0xFF0E9F6E),
  p2: Color(0xFF2CC98F),
  p3: Color(0xFF0B8F9C),
  verde: Color(0xFF15A34A),
  ambar: Color(0xFFD97706),
  erro: Color(0xFFE11D48),
);

/// "Aurora": escuro, violeta → magenta com toque de ciano.
const paletaAurora = Paleta(
  claro: false,
  fundo: Color(0xFF07070D),
  fundo2: Color(0xFF0E0F18),
  cartao: Color(0xFF14151F),
  cartao2: Color(0xFF1B1D2A),
  borda: Color(0x14FFFFFF),
  texto: Color(0xFFF3F3F8),
  texto2: Color(0xFFA6A8BC),
  texto3: Color(0xFF6C6F86),
  p1: Color(0xFF7C6CFF),
  p2: Color(0xFFC45BFF),
  p3: Color(0xFF3FD5FF),
  verde: Color(0xFF3EE6A0),
  ambar: Color(0xFFFFB547),
  erro: Color(0xFFFF6B81),
);

const temas = {'menta': paletaMenta, 'aurora': paletaAurora};

class Cor {
  /// Tema em uso (muda nos Ajustes).
  static Paleta p = paletaMenta;

  static bool get claro => p.claro;
  static Color get fundo => p.fundo;
  static Color get fundo2 => p.fundo2;
  static Color get cartao => p.cartao;
  static Color get cartao2 => p.cartao2;
  static Color get borda => p.borda;
  static Color get texto => p.texto;
  static Color get texto2 => p.texto2;
  static Color get texto3 => p.texto3;
  static Color get violeta => p.p1;
  static Color get magenta => p.p2;
  static Color get ciano => p.p3;
  static Color get verde => p.verde;
  static Color get ambar => p.ambar;
  static Color get erro => p.erro;

  /// Vermelho da faixa de progresso do vídeo (estilo YouTube), igual nos dois temas.
  static const vermelho = Color(0xFFFF2D2D);

  /// Destaque legível por cima de imagem/vídeo escuro.
  static Color get destaqueNoEscuro => p.claro ? const Color(0xFF7CF0C0) : p.p3;

  /// Tinta por cima do fundo (preto no tema claro, branco no escuro), com transparência.
  static Color tinta(double a) => (p.claro ? const Color(0xFF0D1F17) : Colors.white).withValues(alpha: a);

  static LinearGradient get degrade => LinearGradient(colors: [p.p1, p.p2], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static LinearGradient get degradeCiano => LinearGradient(colors: [p.p3, p.p1], begin: Alignment.topLeft, end: Alignment.bottomRight);

  /// Cores para as capas das pastas (cada curso ganha uma, pelo nome).
  static const _capasEscuro = [
    [Color(0xFF7C6CFF), Color(0xFFC45BFF)],
    [Color(0xFF3FD5FF), Color(0xFF5B6CFF)],
    [Color(0xFFFF7A59), Color(0xFFFF3D8B)],
    [Color(0xFF3EE6A0), Color(0xFF1FA2FF)],
    [Color(0xFFFFB547), Color(0xFFFF6B3D)],
    [Color(0xFFB06CFF), Color(0xFF3FD5FF)],
    [Color(0xFFFF5EA8), Color(0xFF8B5CFF)],
    [Color(0xFF20C9A6), Color(0xFF7C6CFF)],
  ];
  static const _capasClaro = [
    [Color(0xFF0E9F6E), Color(0xFF34D399)],
    [Color(0xFF0B8F9C), Color(0xFF2DD4BF)],
    [Color(0xFF65A30D), Color(0xFFA3E635)],
    [Color(0xFF0F766E), Color(0xFF14B8A6)],
    [Color(0xFF16A34A), Color(0xFF86EFAC)],
    [Color(0xFF0369A1), Color(0xFF22D3EE)],
    [Color(0xFFCA8A04), Color(0xFFFACC15)],
    [Color(0xFF047857), Color(0xFF6EE7B7)],
  ];

  static List<Color> capa(String nome) {
    var h = 0;
    for (final c in nome.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    final l = p.claro ? _capasClaro : _capasEscuro;
    return l[h % l.length];
  }
}

class Txt {
  static TextStyle get titulo => TextStyle(fontFamily: 'Bricolage', fontWeight: FontWeight.w800, fontSize: 28, color: Cor.texto, height: 1.1, letterSpacing: -0.5);
  static TextStyle get tituloM => TextStyle(fontFamily: 'Bricolage', fontWeight: FontWeight.w700, fontSize: 20, color: Cor.texto, height: 1.15, letterSpacing: -0.2);
  static TextStyle get secao => TextStyle(fontFamily: 'Bricolage', fontWeight: FontWeight.w700, fontSize: 18, color: Cor.texto, letterSpacing: -0.2);
  static TextStyle get corpo => TextStyle(fontFamily: 'Jakarta', fontWeight: FontWeight.w500, fontSize: 14.5, color: Cor.texto, height: 1.35);
  static TextStyle get corpoForte => TextStyle(fontFamily: 'Jakarta', fontWeight: FontWeight.w700, fontSize: 14.5, color: Cor.texto, height: 1.3);
  static TextStyle get legenda => TextStyle(fontFamily: 'Jakarta', fontWeight: FontWeight.w500, fontSize: 12.5, color: Cor.texto2, height: 1.3);
  static TextStyle get mini => TextStyle(fontFamily: 'Jakarta', fontWeight: FontWeight.w700, fontSize: 11, color: Cor.texto2, letterSpacing: 0.3);
}

ThemeData temaApp() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Cor.claro ? Brightness.light : Brightness.dark,
    fontFamily: 'Jakarta',
    scaffoldBackgroundColor: Cor.fundo,
    colorScheme: (Cor.claro ? const ColorScheme.light() : const ColorScheme.dark()).copyWith(
      primary: Cor.violeta,
      onPrimary: Colors.white,
      secondary: Cor.magenta,
      tertiary: Cor.ciano,
      surface: Cor.cartao,
      onSurface: Cor.texto,
      onSurfaceVariant: Cor.texto2,
      surfaceContainerHighest: Cor.cartao2,
      outline: Cor.borda,
      error: Cor.erro,
    ),
  );
  return base.copyWith(
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: Cor.texto,
      titleTextStyle: Txt.tituloM,
      systemOverlayStyle: (Cor.claro ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light).copyWith(statusBarColor: Colors.transparent),
    ),
    bottomSheetTheme: BottomSheetThemeData(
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
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: Cor.borda)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: Cor.borda)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: Cor.violeta, width: 1.4)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: Cor.violeta),
    dividerColor: Cor.borda,
    dividerTheme: DividerThemeData(color: Cor.borda, thickness: 1, space: 1),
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
