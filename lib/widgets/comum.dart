import 'dart:ui';

import 'package:flutter/material.dart';

import '../biblioteca.dart';
import '../pcloud.dart';
import '../tema.dart';

/// Fundo escuro com manchas de luz desfocadas (efeito "aurora").
class FundoAurora extends StatelessWidget {
  final Widget child;
  final double intensidade;
  const FundoAurora({super.key, required this.child, this.intensidade = 1});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    Widget mancha(Color c, double tam, double op) => Container(
          width: tam,
          height: tam,
          decoration: BoxDecoration(shape: BoxShape.circle, color: c.withValues(alpha: op * intensidade)),
        );
    return Stack(children: [
      Positioned.fill(child: ColoredBox(color: Cor.fundo)),
      Positioned.fill(
        child: RepaintBoundary(
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 70, sigmaY: 70, tileMode: TileMode.decal),
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(top: -w * .35, left: -w * .25, child: mancha(Cor.violeta, w * 1.0, Cor.claro ? .30 : .38)),
              Positioned(top: -w * .2, right: -w * .45, child: mancha(Cor.magenta, w * .85, Cor.claro ? .30 : .26)),
              Positioned(top: w * .55, right: -w * .35, child: mancha(Cor.ciano, w * .6, Cor.claro ? .16 : .12)),
            ]),
          ),
        ),
      ),
      // escurece embaixo para o conteúdo ficar legível
      Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, .45, 1],
              colors: [Cor.fundo.withValues(alpha: 0), Cor.fundo.withValues(alpha: Cor.claro ? .55 : .7), Cor.fundo],
            ),
          ),
        ),
      ),
      Positioned.fill(child: child),
    ]);
  }
}

/// Texto com degradê.
class TextoDegrade extends StatelessWidget {
  final String texto;
  final TextStyle estilo;
  final Gradient? degrade;
  const TextoDegrade(this.texto, {super.key, required this.estilo, this.degrade});

  @override
  Widget build(BuildContext context) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => (degrade ?? Cor.degrade).createShader(Offset.zero & r.size),
        child: Text(texto, style: estilo),
      );
}

/// Botão principal com degradê e brilho.
class BotaoDegrade extends StatelessWidget {
  final String texto;
  final IconData? icone;
  final VoidCallback? aoTocar;
  final bool carregando;
  const BotaoDegrade({super.key, required this.texto, this.icone, this.aoTocar, this.carregando = false});

  @override
  Widget build(BuildContext context) {
    final ativo = aoTocar != null && !carregando;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: ativo || carregando ? 1 : .5,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: Cor.degrade,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [BoxShadow(color: Cor.violeta.withValues(alpha: .45), blurRadius: 24, offset: const Offset(0, 10))],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: ativo ? aoTocar : null,
            child: SizedBox(
              height: 56,
              child: Center(
                child: carregando
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                    : Row(mainAxisSize: MainAxisSize.min, children: [
                        if (icone != null) ...[Icon(icone, color: Colors.white, size: 21), const SizedBox(width: 10)],
                        Text(texto, style: Txt.corpoForte.copyWith(color: Colors.white, fontSize: 15.5)),
                      ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cartão escuro com borda sutil.
class Cartao extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? aoTocar;
  final double raio;
  final Color? cor;
  const Cartao({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.aoTocar, this.raio = 22, this.cor});

  @override
  Widget build(BuildContext context) => Material(
        color: cor ?? Cor.cartao,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(raio), side: BorderSide(color: Cor.borda)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: aoTocar, child: Padding(padding: padding, child: child)),
      );
}

/// Barra fina de progresso em degradê.
class BarraProgresso extends StatelessWidget {
  final double valor;
  final double altura;
  final Color? fundo;
  const BarraProgresso({super.key, required this.valor, this.altura = 4, this.fundo});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(altura),
        child: SizedBox(
          height: altura,
          child: Stack(children: [
            Positioned.fill(child: ColoredBox(color: fundo ?? Cor.tinta(.12))),
            FractionallySizedBox(
              widthFactor: valor.clamp(0.0, 1.0).toDouble(),
              child: DecoratedBox(decoration: BoxDecoration(gradient: Cor.degrade)),
            ),
          ]),
        ),
      );
}

/// Anel de progresso (para as pastas/cursos).
class AnelProgresso extends StatelessWidget {
  final double valor;
  final double tam;
  final Widget? centro;
  const AnelProgresso({super.key, required this.valor, this.tam = 44, this.centro});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: tam,
        height: tam,
        child: CustomPaint(
          painter: _Anel(valor.clamp(0.0, 1.0).toDouble()),
          child: Center(child: centro ?? Text('${(valor * 100).round()}%', style: Txt.mini.copyWith(color: Cor.texto, fontSize: tam * .24))),
        ),
      );
}

class _Anel extends CustomPainter {
  final double v;
  _Anel(this.v);
  @override
  void paint(Canvas c, Size s) {
    final r = Offset.zero & s;
    final dentro = r.deflate(3);
    c.drawArc(dentro, 0, 6.2832, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = Cor.tinta(.13));
    if (v <= 0) return;
    c.drawArc(
        dentro,
        -1.5708,
        6.2832 * v,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..shader = SweepGradient(colors: [Cor.violeta, Cor.magenta, Cor.violeta], transform: GradientRotation(-1.5708)).createShader(r));
  }

  @override
  bool shouldRepaint(_Anel o) => o.v != v;
}

/// Miniatura de uma aula: a imagem do pCloud ou uma capa em degradê.
class Capa extends StatelessWidget {
  final Arquivo arquivo;
  final double raio;
  final bool icone;
  const Capa({super.key, required this.arquivo, this.raio = 16, this.icone = true});

  @override
  Widget build(BuildContext context) {
    final np = nomePasta(arquivo);
    final cores = Cor.capa(np.isEmpty ? arquivo.nome : np);
    final reserva = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [cores[0].withValues(alpha: .85), cores[1].withValues(alpha: .55), Cor.cartao2],
          stops: const [0, .55, 1],
        ),
      ),
      child: Center(
        child: icone
            ? Icon(arquivo.audio ? Icons.graphic_eq_rounded : Icons.play_arrow_rounded, color: Colors.white.withValues(alpha: .9), size: 30)
            : null,
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(raio),
      child: ValueListenableBuilder<int>(
        valueListenable: PCloud.i.capasMudaram,
        builder: (_, __, ___) {
          final url = capaDe(arquivo);
          if (url == null) return reserva;
          return Image.network(
            url,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => reserva,
            frameBuilder: (_, filho, frame, sincrono) => sincrono
                ? filho
                : AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: const Duration(milliseconds: 300), child: frame == null ? reserva : filho),
          );
        },
      ),
    );
  }
}

/// Selo pequeno ("12 aulas", "720p").
class Selo extends StatelessWidget {
  final String texto;
  final IconData? icone;
  final Color? cor;
  final Color? fundo;
  const Selo(this.texto, {super.key, this.icone, this.cor, this.fundo});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(color: fundo ?? Cor.tinta(.06), borderRadius: BorderRadius.circular(100)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icone != null) ...[Icon(icone, size: 13, color: cor ?? Cor.texto2), const SizedBox(width: 4)],
          Text(texto, style: Txt.mini.copyWith(color: cor ?? Cor.texto2)),
        ]),
      );
}

void avisar(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

/// Transição suave entre telas (desliza e aparece).
Route<T> rota<T>(Widget tela) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 380),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (_, __, ___) => tela,
      transitionsBuilder: (_, a, __, filho) {
        final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
        return FadeTransition(
          opacity: c,
          child: SlideTransition(position: Tween(begin: const Offset(0, .04), end: Offset.zero).animate(c), child: filho),
        );
      },
    );

/// Painel que sobe de baixo. Rola quando o conteúdo não cabe (tela pequena ou deitada).
Future<T?> abrirPainel<T>({required BuildContext context, required WidgetBuilder builder}) => showModalBottomSheet<T>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      constraints: BoxConstraints(maxWidth: 600, maxHeight: MediaQuery.sizeOf(context).height * .88),
      builder: (c) => SafeArea(
        top: false,
        child: SingleChildScrollView(child: builder(c)),
      ),
    );

/// Redesenha o app inteiro (depois de trocar o tema), sem perder a tela em que está.
void reconstruirTudo() {
  void r(Element e) {
    e.markNeedsBuild();
    e.visitChildren(r);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(r);
}
