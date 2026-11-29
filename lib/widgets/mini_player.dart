import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../pcloud.dart';
import '../reprodutor.dart';
import '../tema.dart';
import '../telas/player.dart';
import 'comum.dart';

/// Barrinha da aula tocando, embaixo das telas (toque para abrir o player).
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final r = Reprodutor.i;
    return ListenableBuilder(
      listenable: r,
      builder: (context, _) {
        final a = r.atual;
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          transitionBuilder: (c, an) => SizeTransition(sizeFactor: an, axisAlignment: -1, child: FadeTransition(opacity: an, child: c)),
          child: a == null ? const SizedBox(width: double.infinity) : _Barra(key: ValueKey(a.id), a: a, r: r),
        );
      },
    );
  }
}

class _Barra extends StatelessWidget {
  final Arquivo a;
  final Reprodutor r;
  const _Barra({super.key, required this.a, required this.r});

  @override
  Widget build(BuildContext context) {
    final d = r.duracao.inMilliseconds;
    final frac = d <= 0 ? 0.0 : r.posicao.inMilliseconds / d;
    final c = r.ctrl;
    final curso = PCloud.i.cursoDe(a)?.nome ?? PCloud.i.pasta(a.pasta)?.nome ?? '';
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: Material(
          color: Cor.claro ? Cor.cartao : Cor.cartao2,
          elevation: Cor.claro ? 8 : 0,
          shadowColor: Cor.violeta.withValues(alpha: .25),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: Cor.borda)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => abrirPlayer(context),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 6, 8),
                child: Row(children: [
                  SizedBox(
                    width: 84,
                    height: 48,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: c != null && c.value.isInitialized && a.video
                          ? FittedBox(
                              fit: BoxFit.cover,
                              clipBehavior: Clip.hardEdge,
                              child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c)),
                            )
                          : Capa(arquivo: a, raio: 12),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(a.titulo, maxLines: 1, overflow: TextOverflow.ellipsis, style: Txt.corpoForte.copyWith(fontSize: 13.5)),
                      const SizedBox(height: 2),
                      Text(curso, maxLines: 1, overflow: TextOverflow.ellipsis, style: Txt.legenda.copyWith(fontSize: 12)),
                    ]),
                  ),
                  IconButton(
                    onPressed: r.alternar,
                    icon: r.buffering && !r.tocando
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.2))
                        : Icon(r.tocando ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 30, color: Cor.texto),
                  ),
                  IconButton(onPressed: r.fechar, icon: Icon(Icons.close_rounded, color: Cor.texto2)),
                ]),
              ),
              BarraProgresso(valor: frac, altura: 3, fundo: Colors.transparent),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Abre o player (a aula que já está tocando).
void abrirPlayer(BuildContext context) {
  Navigator.of(context).push(rota(const TelaPlayer()));
}

/// Começa uma aula e abre o player.
void tocarAula(BuildContext context, Arquivo a, List<Arquivo> fila) {
  final r = Reprodutor.i;
  if (r.atual?.id != a.id) r.abrir(a, fila);
  abrirPlayer(context);
}
