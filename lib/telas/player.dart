// Tela do player: vídeo com controles próprios (gestos, toque duplo para pular,
// segurar para 2x, brilho e volume deslizando), troca de qualidade, velocidade,
// timer, janela flutuante, tela cheia e a lista das próximas aulas.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../biblioteca.dart';
import '../nativo.dart';
import '../pcloud.dart';
import '../progresso.dart';
import '../reprodutor.dart';
import '../tema.dart';
import '../widgets/comum.dart';

class TelaPlayer extends StatefulWidget {
  const TelaPlayer({super.key});
  @override
  State<TelaPlayer> createState() => _TelaPlayerState();
}

class _TelaPlayerState extends State<TelaPlayer> {
  final r = Reprodutor.i;
  bool _forcado = false; // tela cheia escolhida pelo botão

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp, DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    r.addListener(_mudou);
  }

  @override
  void dispose() {
    r.removeListener(_mudou);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _mudou() {
    final av = r.aviso;
    if (av != null && mounted) {
      r.limparAviso();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) avisar(context, av);
      });
    }
    if (r.atual == null && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
      });
    }
  }

  void _telaCheia(bool deitado) {
    _forcado = true;
    if (deitado) {
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    } else {
      SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final deitado = MediaQuery.orientationOf(context) == Orientation.landscape;
    SystemChrome.setEnabledSystemUIMode(deitado ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: deitado || !Cor.claro ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.light.copyWith(systemNavigationBarIconBrightness: Brightness.dark),
      child: ValueListenableBuilder<bool>(
      valueListenable: Nativo.naJanela,
      builder: (context, janela, _) {
        if (janela) {
          // janela flutuante: só o vídeo
          return Scaffold(backgroundColor: Colors.black, body: _SoVideo(r: r));
        }
        // ao voltar com um vídeo tocando: entra na janela flutuante (se a opção estiver ligada)
        final flutuarAoSair = !deitado && r.atual != null && r.atual!.video && Ajustes.i.janelaAoSair;
        return PopScope(
          canPop: !(deitado && _forcado) && !flutuarAoSair,
          onPopInvokedWithResult: (feito, _) async {
            if (feito) return;
            if (deitado && _forcado) {
              _telaCheia(true);
              return;
            }
            if (flutuarAoSair) {
              final ok = await Nativo.entrarJanela(r.proporcao);
              if (!ok && mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
            }
          },
          child: Scaffold(
            backgroundColor: deitado ? Colors.black : Cor.fundo,
            body: deitado
                ? AreaVideo(r: r, cheia: true, aoTelaCheia: () => _telaCheia(true))
                : Column(children: [
                    ColoredBox(
                      color: Colors.black,
                      child: SafeArea(
                        bottom: false,
                        child: AspectRatio(aspectRatio: 16 / 9, child: AreaVideo(r: r, cheia: false, aoTelaCheia: () => _telaCheia(false))),
                      ),
                    ),
                    Expanded(child: _Detalhes(r: r)),
                  ]),
          ),
        );
      },
    ),
    );
  }
}

class _SoVideo extends StatelessWidget {
  final Reprodutor r;
  const _SoVideo({required this.r});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: r,
        builder: (_, __) => Center(
          child: r.ctrl != null && r.pronto
              ? AspectRatio(aspectRatio: r.proporcao, child: VideoPlayer(r.ctrl!))
              : const CircularProgressIndicator(),
        ),
      );
}

// ═══════════════════════════ área do vídeo ═══════════════════════════

class AreaVideo extends StatefulWidget {
  final Reprodutor r;
  final bool cheia;
  final VoidCallback aoTelaCheia;
  final bool controlesIniciais;
  const AreaVideo({super.key, required this.r, required this.cheia, required this.aoTelaCheia, this.controlesIniciais = true});
  @override
  State<AreaVideo> createState() => _AreaVideoState();
}

enum _Ajuste { brilho, volume }

class _AreaVideoState extends State<AreaVideo> with TickerProviderStateMixin {
  Reprodutor get r => widget.r;
  late bool _controles = widget.controlesIniciais;
  bool _travado = false;
  Timer? _esconder;

  // toque duplo
  int _puloAcumulado = 0;
  bool _puloDireita = true;
  Timer? _puloFim;
  late final AnimationController _onda = AnimationController(vsync: this, duration: const Duration(milliseconds: 550));

  // arrastar para avançar
  Duration? _arrastoAlvo;
  double _arrastoX = 0;
  Duration _arrastoInicio = Duration.zero;

  // brilho / volume
  _Ajuste? _ajuste;
  double _valorAjuste = .5;
  Timer? _ajusteFim;

  bool _segurando = false;

  @override
  void initState() {
    super.initState();
    _agendarEsconder();
  }

  @override
  void dispose() {
    _esconder?.cancel();
    _puloFim?.cancel();
    _ajusteFim?.cancel();
    _onda.dispose();
    if (_segurando) r.velocidadeTemporaria(false);
    super.dispose();
  }

  void _agendarEsconder() {
    _esconder?.cancel();
    _esconder = Timer(const Duration(milliseconds: 3200), () {
      if (mounted && r.tocando && _arrastoAlvo == null) setState(() => _controles = false);
    });
  }

  void _mostrar([bool? v]) {
    setState(() => _controles = v ?? !_controles);
    if (_controles) _agendarEsconder();
  }

  Offset? _toqueDuplo;

  void _duplo(Size tam) {
    final p = _toqueDuplo;
    if (p == null || _travado) return;
    final x = p.dx / tam.width;
    if (x > .38 && x < .62) {
      r.alternar();
      _mostrar(true);
      return;
    }
    final dir = x >= .62;
    final s = Ajustes.i.pulo;
    if (_puloAcumulado != 0 && _puloDireita != dir) _puloAcumulado = 0;
    _puloDireita = dir;
    _puloAcumulado += s;
    r.pular(dir ? s : -s);
    _onda.forward(from: 0);
    _puloFim?.cancel();
    _puloFim = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _puloAcumulado = 0);
    });
    setState(() {});
  }

  Future<void> _ajusteInicio(DragStartDetails d, Size tam) async {
    if (_travado) return;
    final esq = d.localPosition.dx < tam.width / 2;
    _ajuste = esq ? _Ajuste.brilho : _Ajuste.volume;
    final v = esq ? await Nativo.brilho() : await Nativo.volume();
    _valorAjuste = v < 0 ? .5 : v;
    if (mounted) setState(() {});
  }

  void _ajusteMove(DragUpdateDetails d, Size tam) {
    final a = _ajuste;
    if (a == null) return;
    _valorAjuste = (_valorAjuste - d.delta.dy / (tam.height * .8)).clamp(0.0, 1.0).toDouble();
    if (a == _Ajuste.brilho) {
      Nativo.definirBrilho(_valorAjuste < .02 ? .02 : _valorAjuste);
    } else {
      Nativo.definirVolume(_valorAjuste);
    }
    setState(() {});
  }

  void _ajusteFimArrasto() {
    _ajusteFim?.cancel();
    _ajusteFim = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _ajuste = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: r,
      builder: (context, _) {
        return LayoutBuilder(builder: (context, cx) {
          final tam = cx.biggest;
          final mostrar = _controles && r.erro == null;
          return ColoredBox(
            color: Colors.black,
            child: Stack(fit: StackFit.expand, children: [
              // o vídeo
              Center(child: _Imagem(r: r)),

              // gestos
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _mostrar(),
                onDoubleTapDown: (d) => _toqueDuplo = d.localPosition,
                onDoubleTap: () => _duplo(tam),
                onLongPressStart: _travado
                    ? null
                    : (_) {
                        _segurando = true;
                        r.velocidadeTemporaria(true);
                        HapticFeedback.mediumImpact();
                      },
                onLongPressEnd: (_) {
                  _segurando = false;
                  r.velocidadeTemporaria(false);
                },
                onVerticalDragStart: (d) => _ajusteInicio(d, tam),
                onVerticalDragUpdate: (d) => _ajusteMove(d, tam),
                onVerticalDragEnd: (_) => _ajusteFimArrasto(),
                onHorizontalDragStart: _travado || !r.pronto
                    ? null
                    : (d) {
                        _arrastoX = 0;
                        _arrastoInicio = r.posicao;
                        setState(() => _arrastoAlvo = r.posicao);
                      },
                onHorizontalDragUpdate: _travado || !r.pronto
                    ? null
                    : (d) {
                        _arrastoX += d.delta.dx;
                        // a largura da tela toda = 90 s (ou a duração, se for menor)
                        final total = r.duracao.inMilliseconds;
                        final janela = total > 0 && total < 90000 ? total : 90000;
                        var alvo = _arrastoInicio + Duration(milliseconds: (_arrastoX / tam.width * janela).round());
                        if (alvo < Duration.zero) alvo = Duration.zero;
                        if (alvo > r.duracao) alvo = r.duracao;
                        setState(() => _arrastoAlvo = alvo);
                      },
                onHorizontalDragEnd: (_) {
                  final a = _arrastoAlvo;
                  if (a != null) r.ir(a);
                  setState(() => _arrastoAlvo = null);
                  _agendarEsconder();
                },
              ),

              // ondas do toque duplo
              if (_puloAcumulado != 0) _OndaPulo(direita: _puloDireita, segundos: _puloAcumulado, anim: _onda),

              // carregando
              if (r.buffering && r.erro == null)
                const Center(child: IgnorePointer(child: _Carregando())),

              // controles
              IgnorePointer(
                ignoring: !mostrar,
                child: AnimatedOpacity(
                  opacity: mostrar ? 1 : 0,
                  duration: const Duration(milliseconds: 220),
                  child: _travado
                      ? _Trava(aoDestravar: () => setState(() => _travado = false))
                      : _Controles(
                          r: r,
                          cheia: widget.cheia,
                          arrastando: _arrastoAlvo,
                          aoTelaCheia: widget.aoTelaCheia,
                          aoTravar: () {
                            setState(() => _travado = true);
                            _agendarEsconder();
                          },
                          aoMexer: _agendarEsconder,
                        ),
                ),
              ),

              // dica do arrasto
              if (_arrastoAlvo != null)
                Center(
                  child: IgnorePointer(
                    child: _Pilula(
                      icone: _arrastoAlvo! >= _arrastoInicio ? Icons.fast_forward_rounded : Icons.fast_rewind_rounded,
                      texto: '${tempo(_arrastoAlvo!)}  ·  ${_arrastoAlvo! >= _arrastoInicio ? '+' : '−'}${tempo(_arrastoAlvo! - _arrastoInicio < Duration.zero ? _arrastoInicio - _arrastoAlvo! : _arrastoAlvo! - _arrastoInicio)}',
                    ),
                  ),
                ),

              // brilho / volume
              if (_ajuste != null)
                Align(
                  alignment: _ajuste == _Ajuste.brilho ? const Alignment(-.7, 0) : const Alignment(.7, 0),
                  child: IgnorePointer(child: _IndicadorAjuste(brilho: _ajuste == _Ajuste.brilho, valor: _valorAjuste)),
                ),

              // 2x segurando
              if (r.velocidadeDupla)
                const Align(
                  alignment: Alignment(0, -.78),
                  child: IgnorePointer(child: _Pilula(icone: Icons.fast_forward_rounded, texto: '2x enquanto segurar')),
                ),

              // próxima aula
              if (r.contagem != null && r.seguinte != null) _ProximaAula(r: r),

              // erro
              if (r.erro != null) _Erro(r: r),
            ]),
          );
        });
      },
    );
  }
}

class _Imagem extends StatelessWidget {
  final Reprodutor r;
  const _Imagem({required this.r});
  @override
  Widget build(BuildContext context) {
    final c = r.ctrl;
    final a = r.atual;
    if (c != null && c.value.isInitialized && a != null && a.video) {
      return AspectRatio(aspectRatio: r.proporcao, child: VideoPlayer(c));
    }
    if (a == null) return const SizedBox();
    if (a.audio) {
      return _ArteAudio(a: a, tocando: r.tocando);
    }
    // enquanto abre (ou nos prints): a miniatura
    return AspectRatio(aspectRatio: r.proporcao, child: Capa(arquivo: a, raio: 0, icone: false));
  }
}

/// Para aulas só de áudio: arte com ondas.
class _ArteAudio extends StatelessWidget {
  final Arquivo a;
  final bool tocando;
  const _ArteAudio({required this.a, required this.tocando});
  @override
  Widget build(BuildContext context) {
    final cores = Cor.capa(nomePasta(a).isEmpty ? a.nome : nomePasta(a));
    return Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(colors: [cores[0].withValues(alpha: .55), cores[1].withValues(alpha: .18), Colors.black], stops: const [0, .5, 1], radius: 1.1),
      ),
      child: Center(
        child: Icon(Icons.graphic_eq_rounded, size: 72, color: Colors.white.withValues(alpha: tocando ? .95 : .6)),
      ),
    );
  }
}

class _Carregando extends StatelessWidget {
  const _Carregando();
  @override
  Widget build(BuildContext context) => Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: .35), shape: BoxShape.circle),
        padding: const EdgeInsets.all(16),
        child: const CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
      );
}

class _Pilula extends StatelessWidget {
  final IconData icone;
  final String texto;
  const _Pilula({required this.icone, required this.texto});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: .62), borderRadius: BorderRadius.circular(100)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icone, color: Colors.white, size: 20),
          const SizedBox(width: 8),
          Text(texto, style: Txt.corpoForte.copyWith(color: Colors.white, fontSize: 14)),
        ]),
      );
}

class _IndicadorAjuste extends StatelessWidget {
  final bool brilho;
  final double valor;
  const _IndicadorAjuste({required this.brilho, required this.valor});
  @override
  Widget build(BuildContext context) {
    final icone = brilho
        ? (valor > .6 ? Icons.brightness_high_rounded : valor > .25 ? Icons.brightness_medium_rounded : Icons.brightness_low_rounded)
        : (valor == 0 ? Icons.volume_off_rounded : valor < .5 ? Icons.volume_down_rounded : Icons.volume_up_rounded);
    return Container(
      width: 46,
      height: 150,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: .6), borderRadius: BorderRadius.circular(100)),
      child: Column(children: [
        Expanded(
          child: Container(
            width: 6,
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: .2), borderRadius: BorderRadius.circular(6)),
            alignment: Alignment.bottomCenter,
            child: FractionallySizedBox(
              heightFactor: valor,
              child: Container(decoration: BoxDecoration(gradient: Cor.degradeCiano, borderRadius: BorderRadius.circular(6))),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Icon(icone, color: Colors.white, size: 20),
      ]),
    );
  }
}

class _OndaPulo extends StatelessWidget {
  final bool direita;
  final int segundos;
  final Animation<double> anim;
  const _OndaPulo({required this.direita, required this.segundos, required this.anim});
  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: LayoutBuilder(builder: (context, cx) {
          final w = cx.maxWidth * .42;
          return Align(
            alignment: direita ? Alignment.centerRight : Alignment.centerLeft,
            child: AnimatedBuilder(
              animation: anim,
              builder: (_, __) {
                final t = Curves.easeOut.transform(anim.value);
                return ClipPath(
                  clipper: _Meia(direita),
                  child: Container(
                    width: w,
                    height: cx.maxHeight,
                    color: Colors.white.withValues(alpha: .10 + .08 * (1 - t)),
                    child: Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          for (var k = 0; k < 3; k++)
                            Opacity(
                              opacity: ((t * 3 - (direita ? k : 2 - k)).clamp(0.0, 1.0)).toDouble() * .9 + .1,
                              child: Icon(direita ? Icons.play_arrow_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 22, textDirection: direita ? TextDirection.ltr : TextDirection.rtl),
                            ),
                        ]),
                        const SizedBox(height: 4),
                        Text('$segundos segundos', style: Txt.corpoForte.copyWith(color: Colors.white, fontSize: 13)),
                      ]),
                    ),
                  ),
                );
              },
            ),
          );
        }),
      );
}

class _Meia extends CustomClipper<Path> {
  final bool direita;
  _Meia(this.direita);
  @override
  Path getClip(Size s) {
    final p = Path();
    if (direita) {
      p.moveTo(s.width * .25, 0);
      p.quadraticBezierTo(-s.width * .05, s.height / 2, s.width * .25, s.height);
      p.lineTo(s.width, s.height);
      p.lineTo(s.width, 0);
    } else {
      p.moveTo(0, 0);
      p.lineTo(s.width * .75, 0);
      p.quadraticBezierTo(s.width * 1.05, s.height / 2, s.width * .75, s.height);
      p.lineTo(0, s.height);
    }
    p.close();
    return p;
  }

  @override
  bool shouldReclip(_Meia o) => o.direita != direita;
}

class _Trava extends StatelessWidget {
  final VoidCallback aoDestravar;
  const _Trava({required this.aoDestravar});
  @override
  Widget build(BuildContext context) => SafeArea(
        child: Align(
          alignment: const Alignment(0, .8),
          child: Material(
            color: Colors.black.withValues(alpha: .6),
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: aoDestravar,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.lock_rounded, color: Colors.white, size: 20),
                  const SizedBox(width: 8),
                  Text('Tela travada · toque para destravar', style: Txt.corpoForte.copyWith(color: Colors.white, fontSize: 13.5)),
                ]),
              ),
            ),
          ),
        ),
      );
}

// ═══════════════════════════ controles ═══════════════════════════

class _Controles extends StatelessWidget {
  final Reprodutor r;
  final bool cheia;
  final Duration? arrastando;
  final VoidCallback aoTelaCheia, aoTravar, aoMexer;
  const _Controles({required this.r, required this.cheia, required this.arrastando, required this.aoTelaCheia, required this.aoTravar, required this.aoMexer});

  @override
  Widget build(BuildContext context) {
    final a = r.atual;
    final curso = a == null ? '' : nomeCurso(a);
    final grande = cheia ? 62.0 : 54.0;
    return Stack(fit: StackFit.expand, children: [
      // escurece em cima e embaixo
      const IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, .3, .62, 1],
              colors: [Color(0x99000000), Color(0x1A000000), Color(0x1A000000), Color(0xB3000000)],
            ),
          ),
        ),
      ),
      SafeArea(
        top: cheia,
        bottom: cheia,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: cheia ? 18 : 4, vertical: cheia ? 6 : 0),
          child: Column(children: [
            // barra de cima
            Row(children: [
              _Icone(Icons.keyboard_arrow_down_rounded, tam: 30, aoTocar: () => Navigator.of(context).maybePop(), dica: 'Minimizar'),
              Expanded(
                child: cheia
                    ? Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Text(a?.titulo ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: Txt.corpoForte.copyWith(color: Colors.white, fontSize: 16)),
                        if (curso.isNotEmpty) Text(curso, maxLines: 1, overflow: TextOverflow.ellipsis, style: Txt.legenda.copyWith(color: Colors.white70)),
                      ])
                    : const SizedBox(),
              ),
              if (a != null && a.video)
                _Icone(Icons.picture_in_picture_alt_rounded, aoTocar: () => Nativo.entrarJanela(r.proporcao), dica: 'Janela flutuante'),
              _Icone(Icons.lock_open_rounded, aoTocar: aoTravar, dica: 'Travar a tela'),
              _Icone(Icons.tune_rounded, aoTocar: () {
                aoMexer();
                abrirOpcoes(context, r);
              }, dica: 'Opções'),
            ]),
            // centro
            Expanded(
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                _Icone(Icons.skip_previous_rounded, tam: cheia ? 34 : 28, aoTocar: () {
                  aoMexer();
                  r.anterior();
                }),
                SizedBox(width: cheia ? 34 : 22),
                _Icone(Icons.replay_10_rounded, tam: cheia ? 34 : 29, aoTocar: () {
                  aoMexer();
                  r.pular(-Ajustes.i.pulo);
                }),
                SizedBox(width: cheia ? 32 : 22),
                _BotaoTocar(r: r, tam: grande, aoMexer: aoMexer),
                SizedBox(width: cheia ? 32 : 22),
                _Icone(Icons.forward_10_rounded, tam: cheia ? 34 : 29, aoTocar: () {
                  aoMexer();
                  r.pular(Ajustes.i.pulo);
                }),
                SizedBox(width: cheia ? 34 : 22),
                _Icone(Icons.skip_next_rounded, tam: cheia ? 34 : 28, aoTocar: r.seguinte == null
                    ? null
                    : () {
                        aoMexer();
                        r.proxima();
                      }),
              ]),
            ),
            // barra de baixo
            Padding(
              padding: EdgeInsets.fromLTRB(cheia ? 4 : 12, 0, cheia ? 4 : 8, 0),
              child: Row(children: [
                Text(
                  '${tempo(arrastando ?? r.posicao)} / ${tempo(r.duracao)}',
                  style: Txt.corpoForte.copyWith(color: Colors.white, fontSize: 12.5, fontFeatures: const [FontFeature.tabularFigures()]),
                ),
                const Spacer(),
                _Chip(r.velocidade == 1 ? '1x' : '${_vel(r.velocidade)}x', aoTocar: () {
                  aoMexer();
                  abrirVelocidade(context, r);
                }),
                const SizedBox(width: 6),
                if (a != null && a.video)
                  _Chip(r.rotuloQualidade, icone: Icons.hd_rounded, aoTocar: () {
                    aoMexer();
                    abrirQualidade(context, r);
                  }),
                _Icone(cheia ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded, tam: 26, aoTocar: aoTelaCheia, dica: 'Tela cheia'),
              ]),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(cheia ? 8 : 6, 0, cheia ? 8 : 6, cheia ? 6 : 2),
              child: BarraTempo(r: r, aoMexer: aoMexer),
            ),
          ]),
        ),
      ),
    ]);
  }
}

String _vel(double v) {
  final s = v.toStringAsFixed(2);
  return s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
}

class _Icone extends StatelessWidget {
  final IconData icone;
  final double tam;
  final VoidCallback? aoTocar;
  final String? dica;
  const _Icone(this.icone, {this.tam = 24, this.aoTocar, this.dica});
  @override
  Widget build(BuildContext context) => IconButton(
        onPressed: aoTocar,
        tooltip: dica,
        iconSize: tam,
        color: Colors.white,
        disabledColor: Colors.white30,
        icon: Icon(icone, shadows: const [Shadow(color: Colors.black54, blurRadius: 10)]),
      );
}

class _Chip extends StatelessWidget {
  final String texto;
  final IconData? icone;
  final VoidCallback aoTocar;
  const _Chip(this.texto, {this.icone, required this.aoTocar});
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white.withValues(alpha: .14),
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: aoTocar,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icone != null) ...[Icon(icone, color: Colors.white, size: 15), const SizedBox(width: 4)],
              Text(texto, style: Txt.mini.copyWith(color: Colors.white, fontSize: 11.5)),
            ]),
          ),
        ),
      );
}

class _BotaoTocar extends StatelessWidget {
  final Reprodutor r;
  final double tam;
  final VoidCallback aoMexer;
  const _BotaoTocar({required this.r, required this.tam, required this.aoMexer});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () {
          aoMexer();
          HapticFeedback.selectionClick();
          r.alternar();
        },
        child: Container(
          width: tam,
          height: tam,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.black.withValues(alpha: .28),
            border: Border.all(color: Colors.white.withValues(alpha: .92), width: 1.6),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .25), blurRadius: 12)],
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: FadeTransition(opacity: a, child: c)),
            child: Icon(r.tocando ? Icons.pause_rounded : Icons.play_arrow_rounded, key: ValueKey(r.tocando), color: Colors.white, size: tam * .5),
          ),
        ),
      );
}

/// Barra do tempo: mostra o que já carregou, cresce ao arrastar e mostra o tempo em cima.
class BarraTempo extends StatefulWidget {
  final Reprodutor r;
  final VoidCallback? aoMexer;
  const BarraTempo({super.key, required this.r, this.aoMexer});
  @override
  State<BarraTempo> createState() => _BarraTempoState();
}

class _BarraTempoState extends State<BarraTempo> {
  double? _arrasto; // 0–1

  double _frac(double x, double w) => (x / w).clamp(0.0, 1.0).toDouble();

  @override
  Widget build(BuildContext context) {
    final r = widget.r;
    final total = r.duracao.inMilliseconds;
    final pos = total <= 0 ? 0.0 : r.posicao.inMilliseconds / total;
    final buf = total <= 0 ? 0.0 : r.bufferFim.inMilliseconds / total;
    return LayoutBuilder(builder: (context, cx) {
      final w = cx.maxWidth;
      final v = _arrasto ?? pos.clamp(0.0, 1.0).toDouble();
      final ativo = _arrasto != null;
      void fim() {
        final a = _arrasto;
        if (a != null && total > 0) r.ir(Duration(milliseconds: (a * total).round()));
        setState(() => _arrasto = null);
        widget.aoMexer?.call();
      }

      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (d) => setState(() => _arrasto = _frac(d.localPosition.dx, w)),
        onHorizontalDragUpdate: (d) {
          setState(() => _arrasto = _frac(d.localPosition.dx, w));
          widget.aoMexer?.call();
        },
        onHorizontalDragEnd: (_) => fim(),
        onTapDown: (d) => setState(() => _arrasto = _frac(d.localPosition.dx, w)),
        onTapUp: (_) => fim(),
        onTapCancel: () => setState(() => _arrasto = null),
        child: SizedBox(
          height: 30,
          child: Stack(clipBehavior: Clip.none, alignment: Alignment.centerLeft, children: [
            // trilho
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              height: ativo ? 6 : 4,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: .22), borderRadius: BorderRadius.circular(6)),
            ),
            // carregado
            FractionallySizedBox(
              widthFactor: buf.clamp(0.0, 1.0).toDouble(),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                height: ativo ? 6 : 4,
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: .38), borderRadius: BorderRadius.circular(6)),
              ),
            ),
            // assistido (vermelho, estilo YouTube)
            FractionallySizedBox(
              widthFactor: v,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                height: ativo ? 6 : 4,
                decoration: BoxDecoration(color: Cor.vermelho, borderRadius: BorderRadius.circular(6)),
              ),
            ),
            // bolinha
            Positioned(
              left: v * w - (ativo ? 10 : 7),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: ativo ? 20 : 14,
                height: ativo ? 20 : 14,
                decoration: BoxDecoration(
                  color: Cor.vermelho,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: Cor.vermelho.withValues(alpha: .6), blurRadius: ativo ? 14 : 7)],
                ),
              ),
            ),
            // tempo em cima do dedo
            if (ativo && total > 0)
              Positioned(
                left: (v * w - 36).clamp(0.0, w - 72).toDouble(),
                bottom: 30,
                child: Container(
                  width: 72,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(color: Cor.cartao2, borderRadius: BorderRadius.circular(10), border: Border.all(color: Cor.borda)),
                  child: Text(tempo(Duration(milliseconds: (v * total).round())), textAlign: TextAlign.center, style: Txt.corpoForte.copyWith(fontSize: 13)),
                ),
              ),
          ]),
        ),
      );
    });
  }
}

class _ProximaAula extends StatelessWidget {
  final Reprodutor r;
  const _ProximaAula({required this.r});
  @override
  Widget build(BuildContext context) {
    final s = r.seguinte!;
    final c = r.contagem ?? 0;
    return Container(
      color: Colors.black.withValues(alpha: .72),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Row(children: [
          SizedBox(
            width: 120,
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(fit: StackFit.expand, children: [
                Capa(arquivo: s, raio: 12),
                Center(
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: (c + 1) / 5, end: c / 5),
                      duration: const Duration(seconds: 1),
                      builder: (_, t, __) => CircularProgressIndicator(value: 1 - t, strokeWidth: 3.4, color: Colors.white, backgroundColor: Colors.white24),
                    ),
                  ),
                ),
                Center(child: Text('$c', style: Txt.tituloM.copyWith(color: Colors.white))),
              ]),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('PRÓXIMA AULA', style: Txt.mini.copyWith(color: Cor.destaqueNoEscuro, letterSpacing: 1.2)),
              const SizedBox(height: 4),
              Text(s.titulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: Txt.corpoForte.copyWith(color: Colors.white)),
              const SizedBox(height: 8),
              Row(children: [
                TextButton(onPressed: r.cancelarProxima, child: const Text('Cancelar')),
                const SizedBox(width: 4),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: Cor.violeta, visualDensity: VisualDensity.compact),
                  onPressed: () {
                    r.cancelarProxima();
                    r.proxima();
                  },
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text('Assistir'),
                ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Erro extends StatelessWidget {
  final Reprodutor r;
  const _Erro({required this.r});
  @override
  Widget build(BuildContext context) => Container(
        color: Colors.black.withValues(alpha: .8),
        padding: const EdgeInsets.all(20),
        alignment: Alignment.center,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.wifi_off_rounded, color: Cor.erro, size: 34),
          const SizedBox(height: 10),
          Text(r.erro ?? '', textAlign: TextAlign.center, style: Txt.corpo.copyWith(color: Colors.white)),
          const SizedBox(height: 14),
          Row(mainAxisSize: MainAxisSize.min, children: [
            TextButton(onPressed: () => Navigator.of(context).maybePop(), child: const Text('Voltar')),
            const SizedBox(width: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Cor.violeta),
              onPressed: r.tentarDeNovo,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Tentar de novo'),
            ),
          ]),
        ]),
      );
}

// ═══════════════════════════ abaixo do vídeo ═══════════════════════════

class _Detalhes extends StatelessWidget {
  final Reprodutor r;
  const _Detalhes({required this.r});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([r, Progresso.i]),
      builder: (context, _) {
        final a = r.atual;
        if (a == null) return const SizedBox();
        final caminho = trilha(a).join('  ›  ');
        final idx = r.indice;
        final vista = Progresso.i.vista(a.id);
        final materiais = a.doVk ? const <Arquivo>[] : (PCloud.i.pasta(a.pasta)?.materiais ?? const <Arquivo>[]);
        return CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (caminho.isNotEmpty)
                  TextoDegrade(caminho.toUpperCase(), estilo: Txt.mini.copyWith(letterSpacing: 1.1), degrade: Cor.degradeCiano),
                const SizedBox(height: 6),
                Text(a.titulo, style: Txt.tituloM.copyWith(fontSize: 21)),
                const SizedBox(height: 10),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  if (idx >= 0 && r.fila.length > 1) Selo('Aula ${idx + 1} de ${r.fila.length}', icone: Icons.video_library_rounded),
                  if (r.duracao > Duration.zero) Selo(duracaoCurta(r.duracao), icone: Icons.schedule_rounded),
                  if (a.video) Selo(r.rotuloQualidade, icone: Icons.hd_rounded),
                  if (r.dormirEm != null || r.dormirNoFim)
                    Selo(r.dormirNoFim ? 'Para no fim da aula' : 'Para às ${_hora(r.dormirEm!)}', icone: Icons.bedtime_rounded, cor: Cor.ambar),
                ]),
                const SizedBox(height: 16),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  child: Row(children: [
                    _Acao(
                      icone: vista ? Icons.check_circle_rounded : Icons.check_circle_outline_rounded,
                      texto: vista ? 'Assistida' : 'Marcar vista',
                      destaque: vista,
                      aoTocar: () => Progresso.i.marcarVista(a.id, !vista),
                    ),
                    _Acao(icone: Icons.speed_rounded, texto: '${_vel(r.velocidade)}x', aoTocar: () => abrirVelocidade(context, r)),
                    if (a.video) _Acao(icone: Icons.high_quality_rounded, texto: 'Qualidade', aoTocar: () => abrirQualidade(context, r)),
                    _Acao(icone: Icons.bedtime_outlined, texto: 'Timer', aoTocar: () => abrirTimer(context, r)),
                    if (a.video) _Acao(icone: Icons.picture_in_picture_alt_rounded, texto: 'Janela', aoTocar: () => Nativo.entrarJanela(r.proporcao)),
                  ]),
                ),
                if (materiais.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  Text('Materiais da aula', style: Txt.secao),
                  const SizedBox(height: 10),
                  for (final m in materiais) _Material(m: m),
                ],
                if (r.fila.length > 1) ...[
                  const SizedBox(height: 22),
                  Row(children: [
                    Expanded(child: Text('Nesta pasta', style: Txt.secao)),
                    Text('${r.fila.where((x) => Progresso.i.vista(x.id)).length} de ${r.fila.length} vistas', style: Txt.legenda),
                  ]),
                  const SizedBox(height: 8),
                ],
              ]),
            ),
          ),
          if (r.fila.length > 1)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              sliver: SliverList.builder(
                itemCount: r.fila.length,
                itemBuilder: (context, i) => ItemAula(
                  a: r.fila[i],
                  numero: i + 1,
                  atual: r.fila[i].id == a.id,
                  tocando: r.tocando,
                  aoTocar: () {
                    if (r.fila[i].id != a.id) r.abrir(r.fila[i], r.fila);
                  },
                ),
              ),
            )
          else
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ]);
      },
    );
  }
}

String _hora(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

class _Acao extends StatelessWidget {
  final IconData icone;
  final String texto;
  final VoidCallback aoTocar;
  final bool destaque;
  const _Acao({required this.icone, required this.texto, required this.aoTocar, this.destaque = false});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Material(
          color: destaque ? Cor.verde.withValues(alpha: .14) : Cor.cartao,
          shape: StadiumBorder(side: BorderSide(color: destaque ? Cor.verde.withValues(alpha: .4) : Cor.borda)),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: aoTocar,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icone, size: 18, color: destaque ? Cor.verde : Cor.texto),
                const SizedBox(width: 7),
                Text(texto, style: Txt.corpoForte.copyWith(fontSize: 13, color: destaque ? Cor.verde : Cor.texto)),
              ]),
            ),
          ),
        ),
      );
}

class _Material extends StatelessWidget {
  final Arquivo m;
  const _Material({required this.m});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Cartao(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          raio: 16,
          aoTocar: () async {
            try {
              final u = await PCloud.i.linkMaterial(m);
              await Nativo.abrir(u);
            } catch (e) {
              if (context.mounted) avisar(context, '$e');
            }
          },
          child: Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: Cor.ambar.withValues(alpha: .14), borderRadius: BorderRadius.circular(10)),
              child: Icon(m.ext == 'pdf' ? Icons.picture_as_pdf_rounded : Icons.description_rounded, color: Cor.ambar, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(m.titulo, maxLines: 2, overflow: TextOverflow.ellipsis, style: Txt.corpo)),
            Icon(Icons.open_in_new_rounded, color: Cor.texto3, size: 18),
          ]),
        ),
      );
}

/// Uma linha de aula (usada no player e nas pastas).
class ItemAula extends StatelessWidget {
  final Arquivo a;
  final int numero;
  final bool atual, tocando;
  final VoidCallback aoTocar;
  final VoidCallback? aoSegurar;
  const ItemAula({super.key, required this.a, required this.numero, required this.aoTocar, this.atual = false, this.tocando = false, this.aoSegurar});

  @override
  Widget build(BuildContext context) {
    final m = Progresso.i.de(a.id);
    final vista = m?.vista ?? false;
    final frac = m?.fracao ?? 0;
    final dur = a.duracao > 0 ? a.duracaoD : (m != null && m.dur > 0 ? Duration(milliseconds: m.dur) : null);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: atual ? Cor.violeta.withValues(alpha: .12) : Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: aoTocar,
          onLongPress: aoSegurar,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(children: [
              SizedBox(
                width: 132,
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Stack(fit: StackFit.expand, children: [
                    Capa(arquivo: a, raio: 12),
                    if (dur != null)
                      Positioned(
                        right: 6,
                        bottom: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(color: Colors.black.withValues(alpha: .72), borderRadius: BorderRadius.circular(6)),
                          child: Text(tempo(dur), style: Txt.mini.copyWith(color: Colors.white, fontSize: 10.5)),
                        ),
                      ),
                    if (atual)
                      Container(
                        decoration: BoxDecoration(color: Colors.black.withValues(alpha: .45), borderRadius: BorderRadius.circular(12)),
                        child: Center(child: _Equalizador(ativo: tocando)),
                      ),
                    if (frac > 0 && !vista)
                      Positioned(left: 0, right: 0, bottom: 0, child: BarraProgresso(valor: frac, altura: 3, fundo: Colors.black45, cor: Cor.vermelho)),
                  ]),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    a.titulo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Txt.corpoForte.copyWith(fontSize: 13.5, color: vista && !atual ? Cor.texto2 : Cor.texto),
                  ),
                  const SizedBox(height: 5),
                  Row(children: [
                    if (vista) ...[
                      Icon(Icons.check_circle_rounded, size: 14, color: Cor.verde),
                      const SizedBox(width: 4),
                      Text('Assistida', style: Txt.legenda.copyWith(color: Cor.verde, fontSize: 12)),
                    ] else if (atual)
                      TextoDegrade('Tocando agora', estilo: Txt.legenda.copyWith(fontWeight: FontWeight.w700, fontSize: 12))
                    else if (frac > 0 && m != null)
                      Text('Faltam ${duracaoCurta(m.falta)}', style: Txt.legenda.copyWith(fontSize: 12))
                    else if (a.externo)
                      Text('Abre no navegador', style: Txt.legenda.copyWith(fontSize: 12, color: Cor.ambar))
                    else
                      Text(a.audio ? 'Áudio · aula $numero' : 'Aula $numero', style: Txt.legenda.copyWith(fontSize: 12)),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Barrinhas animadas de "tocando agora".
class _Equalizador extends StatefulWidget {
  final bool ativo;
  const _Equalizador({required this.ativo});
  @override
  State<_Equalizador> createState() => _EqualizadorState();
}

class _EqualizadorState extends State<_Equalizador> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    if (widget.ativo) _c.repeat();
  }

  @override
  void didUpdateWidget(_Equalizador o) {
    super.didUpdateWidget(o);
    if (widget.ativo && !_c.isAnimating) _c.repeat();
    if (!widget.ativo) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var k = 0; k < 4; k++)
            Container(
              width: 4,
              height: 6 + 14 * (.5 + .5 * _onda(_c.value * 6.2832 + k * 1.3)),
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(gradient: Cor.degradeCiano, borderRadius: BorderRadius.circular(3)),
            ),
        ]),
      );

  double _onda(double x) {
    // seno aproximado (evita importar dart:math só por isso)
    x = x % 6.2832;
    final y = x < 3.1416 ? x : x - 3.1416;
    final s = 4 * y * (3.1416 - y) / (3.1416 * 3.1416);
    return x < 3.1416 ? s : -s;
  }
}

// ═══════════════════════════ painéis ═══════════════════════════

Future<void> abrirVelocidade(BuildContext context, Reprodutor r) => abrirPainel(context: context, builder: (_) => _PainelVelocidade(r: r),
    );

class _PainelVelocidade extends StatefulWidget {
  final Reprodutor r;
  const _PainelVelocidade({required this.r});
  @override
  State<_PainelVelocidade> createState() => _PainelVelocidadeState();
}

class _PainelVelocidadeState extends State<_PainelVelocidade> {
  late double v = widget.r.velocidade;
  static const _rapidas = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 2.5];

  void _mudar(double x) {
    setState(() => v = x);
    widget.r.definirVelocidade(x);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('Velocidade', style: Txt.tituloM)),
            TextoDegrade('${_vel(v)}x', estilo: Txt.titulo.copyWith(fontSize: 30)),
          ]),
          const SizedBox(height: 4),
          Text('Dica: segure o dedo no vídeo para ver em 2x só enquanto segurar.', style: Txt.legenda),
          const SizedBox(height: 16),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final x in _rapidas)
              ChoiceChip(
                label: Text('${_vel(x)}x'),
                selected: (v - x).abs() < .01,
                onSelected: (_) => _mudar(x),
                showCheckmark: false,
                selectedColor: Cor.violeta,
                backgroundColor: Cor.cartao,
                labelStyle: Txt.corpoForte.copyWith(fontSize: 13.5, color: (v - x).abs() < .01 ? Colors.white : Cor.texto),
                side: BorderSide(color: Cor.borda),
                shape: const StadiumBorder(),
              ),
          ]),
          const SizedBox(height: 12),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: Cor.violeta,
              inactiveTrackColor: Cor.cartao2,
              thumbColor: Cor.claro ? Cor.violeta : Colors.white,
              overlayColor: Cor.violeta.withValues(alpha: .2),
              trackHeight: 5,
            ),
            child: Slider(
              value: v.clamp(.5, 3.0).toDouble(),
              min: .5,
              max: 3.0,
              divisions: 50,
              onChanged: (x) => setState(() => v = double.parse(x.toStringAsFixed(2))),
              onChangeEnd: (x) => _mudar(double.parse(x.toStringAsFixed(2))),
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('0,5x', style: Txt.legenda),
            Text('3x', style: Txt.legenda),
          ]),
        ]),
      );
}

Future<void> abrirQualidade(BuildContext context, Reprodutor r) => abrirPainel(context: context, builder: (ctx) => ListenableBuilder(
        listenable: r,
        builder: (ctx, _) {
          final a = r.atual;
          String desc(String q) => switch (q) {
                'auto' => 'Original no Wi-Fi, mais leve nos dados móveis',
                'original' => a != null && a.altura > 0 ? 'O arquivo como foi enviado (${a.altura}p) · melhor imagem' : 'O arquivo como foi enviado · melhor imagem',
                '720' => 'HD · boa imagem, uso moderado de dados',
                '480' => 'Equilíbrio entre imagem e dados',
                '360' => 'Economiza dados',
                '240' => 'Pouco dado, imagem simples',
                _ => 'Mínimo de dados · bom para só ouvir',
              };
          return Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: EdgeInsets.fromLTRB(8, 0, 8, 4), child: Text('Qualidade', style: Txt.tituloM)),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
                child: Text('Muda na hora e continua do mesmo ponto.', style: Txt.legenda),
              ),
              for (final q in r.qualidades)
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  selected: r.escolha == q,
                  selectedTileColor: Cor.violeta.withValues(alpha: .14),
                  onTap: () {
                    r.mudarQualidade(q);
                    Navigator.of(ctx).pop();
                  },
                  leading: Icon(
                    r.escolha == q ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    color: r.escolha == q ? Cor.violeta : Cor.texto3,
                  ),
                  title: Row(children: [
                    Text(nomeQualidade(q), style: Txt.corpoForte),
                    if (q == 'auto' && r.escolha == 'auto') ...[
                      const SizedBox(width: 8),
                      Selo('agora: ${r.tocandoEm == 'original' ? 'original' : '${r.tocandoEm}p'}', cor: Cor.ciano),
                    ],
                  ]),
                  subtitle: Text(desc(q), style: Txt.legenda),
                ),
              if (r.trocandoQualidade)
                const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator()),
            ]),
          );
        },
      ),
    );

Future<void> abrirTimer(BuildContext context, Reprodutor r) => abrirPainel(context: context, builder: (ctx) {
        Widget op(String t, IconData i, VoidCallback f) => ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              leading: Icon(i, color: Cor.texto2),
              title: Text(t, style: Txt.corpoForte),
              onTap: () {
                f();
                Navigator.of(ctx).pop();
              },
            );
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: EdgeInsets.fromLTRB(8, 0, 8, 4), child: Text('Timer para parar', style: Txt.tituloM)),
            Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 8), child: Text('Bom para ouvir a aula antes de dormir.', style: Txt.legenda)),
            for (final m in const [15, 30, 45, 60]) op('Em $m minutos', Icons.timer_outlined, () => r.dormir(Duration(minutes: m))),
            op('No fim desta aula', Icons.stop_circle_outlined, () => r.dormir(null, noFim: true)),
            if (r.dormirEm != null || r.dormirNoFim) op('Desligar o timer', Icons.timer_off_outlined, () => r.dormir(null)),
          ]),
        );
      },
    );

Future<void> abrirOpcoes(BuildContext context, Reprodutor r) => abrirPainel(context: context, builder: (ctx) {
        final a = r.atual;
        Widget op(String t, String? s, IconData i, VoidCallback f) => ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              leading: Icon(i, color: Cor.texto2),
              title: Text(t, style: Txt.corpoForte),
              subtitle: s == null ? null : Text(s, style: Txt.legenda),
              onTap: () {
                Navigator.of(ctx).pop();
                f();
              },
            );
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            op('Velocidade', '${_vel(r.velocidade)}x', Icons.speed_rounded, () => abrirVelocidade(context, r)),
            if (a != null && a.video) op('Qualidade', r.rotuloQualidade, Icons.high_quality_rounded, () => abrirQualidade(context, r)),
            if (a != null && a.video && !a.doVk && !r.audioCorrigido)
              op('Sem som? Corrigir áudio', 'Usa a versão convertida do pCloud (com som)', Icons.volume_up_rounded, r.corrigirAudio),
            op('Timer para parar', r.dormirEm != null ? 'Para às ${_hora(r.dormirEm!)}' : (r.dormirNoFim ? 'No fim da aula' : 'Desligado'), Icons.bedtime_outlined,
                () => abrirTimer(context, r)),
            if (a != null)
              op(Progresso.i.vista(a.id) ? 'Desmarcar como assistida' : 'Marcar como assistida', null, Icons.check_circle_outline_rounded,
                  () => Progresso.i.marcarVista(a.id, !Progresso.i.vista(a.id))),
            op('Fechar o player', 'Para a aula e tira a notificação', Icons.close_rounded, r.fechar),
          ]),
        );
      },
    );
