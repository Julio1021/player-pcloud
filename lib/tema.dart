// Visual do app: temas claros sólidos (Azul Royal e Laranja).
// Fontes: Bricolage (títulos) e Jakarta (texto).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Paleta de um tema.
class Paleta {
  final bool claro;
  final Color fundo, fundo2, cartao, cartao2, borda, texto, texto2, texto3;
  final Color p1, p2, p3; // primária, secundária (degradê) e destaque
  final Color verde, ambar, erro;
  final List<List<Color>> capas; // cores das capas de curso (degradês)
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
    required this.capas,
  });
}

const _capasAzul = [
  [Color(0xFF2B55DF), Color(0xFF4E7BFF)],
  [Color(0xFF1D4ED8), Color(0xFF38BDF8)],
  [Color(0xFF4338CA), Color(0xFF6366F1)],
  [Color(0xFF0369A1), Color(0xFF22D3EE)],
  [Color(0xFF3B5BDB), Color(0xFF748FFC)],
  [Color(0xFF075985), Color(0xFF38BDF8)],
  [Color(0xFF5B21B6), Color(0xFF7C8BFF)],
  [Color(0xFF1E40AF), Color(0xFF60A5FA)],
];

const _capasLaranja = [
  [Color(0xFFF97316), Color(0xFFFDBA74)],
  [Color(0xFFEA580C), Color(0xFFFB923C)],
  [Color(0xFFB45309), Color(0xFFF59E0B)],
  [Color(0xFF78716C), Color(0xFFBCB6AF)],
  [Color(0xFFC2410C), Color(0xFFFB923C)],
  [Color(0xFF57534E), Color(0xFFA8A29E)],
  [Color(0xFFD97706), Color(0xFFFCD34D)],
  [Color(0xFF9A3412), Color(0xFFF97316)],
];

/// "Azul Royal": claro, azul royal sólido.
const paletaAzul = Paleta(
  claro: true,
  fundo: Color(0xFFF1F4FD),
  fundo2: Color(0xFFFFFFFF),
  cartao: Color(0xFFFFFFFF),
  cartao2: Color(0xFFE6ECFB),
  borda: Color(0x14173A8A),
  texto: Color(0xFF0E1A3C),
  texto2: Color(0xFF47527A),
  texto3: Color(0xFF8991B4),
  p1: Color(0xFF2B55DF),
  p2: Color(0xFF4E7BFF),
  p3: Color(0xFF2E86E6),
  verde: Color(0xFF15A34A),
  ambar: Color(0xFFD97706),
  erro: Color(0xFFE11D48),
  capas: _capasAzul,
);

/// "Laranja": claro, laranja sólido sobre cinza.
const paletaLaranja = Paleta(
  claro: true,
  fundo: Color(0xFFF5F5F4),
  fundo2: Color(0xFFFFFFFF),
  cartao: Color(0xFFFFFFFF),
  cartao2: Color(0xFFECECEA),
  borda: Color(0x14292524),
  texto: Color(0xFF1C1917),
  texto2: Color(0xFF57534E),
  texto3: Color(0xFF9A948E),
  p1: Color(0xFFF15A00),
  p2: Color(0xFFFF8A3D),
  p3: Color(0xFF64748B),
  verde: Color(0xFF16A34A),
  ambar: Color(0xFFB45309),
  erro: Color(0xFFDC2626),
  capas: _capasLaranja,
);

const temas = {'azul': paletaAzul, 'laranja': paletaLaranja};

class Cor {
  /// Tema em uso (muda nos Ajustes).
  static Paleta p = paletaAzul;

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
  static List<Color> capa(String nome) {
    var h = 0;
    for (final c in nome.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return p.capas[h % p.capas.length];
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
