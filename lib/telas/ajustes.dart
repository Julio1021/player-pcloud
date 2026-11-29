// Ajustes: conta, pasta das aulas, qualidade no Wi-Fi e nos dados, velocidade,
// toque duplo, próxima aula automática e o que fazer ao sair do app.
import 'package:flutter/material.dart';

import '../pcloud.dart';
import '../progresso.dart';
import '../reprodutor.dart';
import '../tema.dart';
import '../vk.dart';
import '../widgets/comum.dart';
import 'vk.dart';

class TelaAjustes extends StatelessWidget {
  const TelaAjustes({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListenableBuilder(
        listenable: Listenable.merge([Ajustes.i, PCloud.i, Vk.i]),
        builder: (context, _) {
          final aj = Ajustes.i;
          final pc = PCloud.i;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
            // conta
            Cartao(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(gradient: Cor.degrade, borderRadius: BorderRadius.circular(16)),
                  child: const Icon(Icons.cloud_rounded, color: Colors.white),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Conta pCloud', style: Txt.legenda),
                    Text(pc.email ?? 'Conectado', maxLines: 1, overflow: TextOverflow.ellipsis, style: Txt.corpoForte),
                    Text(pc.host == 'eapi.pcloud.com' ? 'Servidor da Europa' : 'Servidor dos EUA', style: Txt.legenda.copyWith(fontSize: 11.5)),
                  ]),
                ),
                TextButton(
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        backgroundColor: Cor.cartao2,
                        title: const Text('Sair da conta?'),
                        content: const Text('O progresso das aulas continua guardado neste celular.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
                          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sair')),
                        ],
                      ),
                    );
                    if (ok == true) {
                      await Reprodutor.i.fechar();
                      await pc.sair();
                      if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
                    }
                  },
                  child: Text('Sair', style: TextStyle(color: Cor.erro)),
                ),
              ]),
            ),
            const _Grupo('Aparência'),
            Row(children: [
              Expanded(child: _CartaoTema(id: 'azul', nome: 'Azul Royal', sub: 'Claro · azul', atual: aj.tema)),
              const SizedBox(width: 10),
              Expanded(child: _CartaoTema(id: 'laranja', nome: 'Laranja', sub: 'Claro · laranja/cinza', atual: aj.tema)),
            ]),
            const _Grupo('Biblioteca'),
            _Linha(
              icone: Icons.folder_special_rounded,
              titulo: 'Pasta das aulas',
              sub: pc.raizId == 0 ? 'A conta inteira' : pc.raizNome,
              aoTocar: () => Navigator.of(context).push(rota(const TelaEscolherPasta())),
            ),
            _Linha(
              icone: Icons.sync_rounded,
              titulo: 'Atualizar a lista agora',
              sub: pc.atualizando
                  ? 'Atualizando…'
                  : pc.atualizadoEm == null
                      ? 'Busca no pCloud as aulas novas'
                      : 'Última vez: ${_quando(pc.atualizadoEm!)}',
              aoTocar: pc.atualizar,
            ),
            const _Grupo('VK'),
            if (!Vk.i.conectado)
              _Linha(icone: Icons.link_rounded, titulo: 'Conectar o VK', sub: 'Para assistir aos vídeos do VK neste player', aoTocar: () => conectarVk(context))
            else ...[
              _Linha(
                icone: Icons.smart_display_rounded,
                titulo: Vk.i.nome ?? 'Conta do VK',
                sub: 'Conectado · app ${Vk.i.nomeClienteAtual}',
                aoTocar: () => trocarModoVk(context),
              ),
              _Linha(
                icone: Icons.logout_rounded,
                titulo: 'Desconectar o VK',
                sub: 'O progresso das aulas continua guardado',
                aoTocar: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      backgroundColor: Cor.cartao2,
                      title: const Text('Desconectar o VK?'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
                        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Desconectar')),
                      ],
                    ),
                  );
                  if (ok == true) await Vk.i.sair();
                },
              ),
            ],
            const _Grupo('Qualidade'),
            _Escolha(
              icone: Icons.wifi_rounded,
              titulo: 'No Wi-Fi',
              valor: aj.qualidadeWifi,
              opcoes: const ['auto', 'original', '720', '480', '360'],
              aoMudar: (v) => aj.mudar((a) => a.qualidadeWifi = v),
              rotulo: (v) => v == 'auto' ? 'Automática (original)' : nomeQualidade(v),
            ),
            _Escolha(
              icone: Icons.signal_cellular_alt_rounded,
              titulo: 'Nos dados móveis',
              valor: aj.qualidadeDados,
              opcoes: const ['original', '720', '480', '360', '240', '144'],
              aoMudar: (v) => aj.mudar((a) => a.qualidadeDados = v),
              rotulo: nomeQualidade,
            ),
            const _Grupo('Reprodução'),
            _Escolha(
              icone: Icons.speed_rounded,
              titulo: 'Velocidade padrão',
              valor: '${aj.velocidade}',
              opcoes: const ['0.75', '1.0', '1.25', '1.5', '1.75', '2.0'],
              aoMudar: (v) => aj.mudar((a) => a.velocidade = double.parse(v)),
              rotulo: (v) => '${v.replaceAll('.0', '').replaceAll('.', ',')}x',
            ),
            _Interruptor(
              icone: Icons.history_rounded,
              titulo: 'Manter a última velocidade usada',
              sub: 'A próxima aula abre na mesma velocidade',
              valor: aj.lembrarVelocidade,
              aoMudar: (v) => aj.mudar((a) => a.lembrarVelocidade = v),
            ),
            _Escolha(
              icone: Icons.touch_app_rounded,
              titulo: 'Toque duplo pula',
              valor: '${aj.pulo}',
              opcoes: const ['5', '10', '15', '30'],
              aoMudar: (v) => aj.mudar((a) => a.pulo = int.parse(v)),
              rotulo: (v) => '$v segundos',
            ),
            _Interruptor(
              icone: Icons.playlist_play_rounded,
              titulo: 'Tocar a próxima aula sozinho',
              sub: 'Com 5 segundos para cancelar',
              valor: aj.proximaAuto,
              aoMudar: (v) => aj.mudar((a) => a.proximaAuto = v),
            ),
            _Interruptor(
              icone: Icons.picture_in_picture_alt_rounded,
              titulo: 'Janela flutuante ao sair do app',
              sub: aj.janelaAoSair ? 'O vídeo continua numa janelinha' : 'Continua tocando só o áudio (com controles na notificação)',
              valor: aj.janelaAoSair,
              aoMudar: (v) => aj.mudar((a) => a.janelaAoSair = v),
            ),
            const SizedBox(height: 24),
            Center(child: Text('Minhas Aulas · versão 1.0', style: Txt.legenda.copyWith(color: Cor.texto3))),
          ]);
        },
      ),
    );
  }
}

/// Escolha do tema, com uma miniatura das cores.
class _CartaoTema extends StatelessWidget {
  final String id, nome, sub, atual;
  const _CartaoTema({required this.id, required this.nome, required this.sub, required this.atual});

  @override
  Widget build(BuildContext context) {
    final p = temas[id]!;
    final sel = id == atual;
    return GestureDetector(
      onTap: () => Ajustes.i.mudar((a) => a.tema = id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Cor.cartao,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: sel ? Cor.violeta : Cor.borda, width: sel ? 2 : 1),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // miniatura da tela
          AspectRatio(
            aspectRatio: 1.5,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: p.fundo, borderRadius: BorderRadius.circular(12), border: Border.all(color: p.borda)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(width: 46, height: 7, decoration: BoxDecoration(color: p.texto, borderRadius: BorderRadius.circular(4))),
                const SizedBox(height: 6),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [p.p1, p.p2], begin: Alignment.topLeft, end: Alignment.bottomRight),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Center(child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 18)),
                  ),
                ),
                const SizedBox(height: 6),
                Row(children: [
                  Expanded(child: Container(height: 12, decoration: BoxDecoration(color: p.cartao, borderRadius: BorderRadius.circular(4), border: Border.all(color: p.borda)))),
                  const SizedBox(width: 5),
                  Expanded(child: Container(height: 12, decoration: BoxDecoration(color: p.cartao, borderRadius: BorderRadius.circular(4), border: Border.all(color: p.borda)))),
                ]),
              ]),
            ),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(nome, style: Txt.corpoForte),
                Text(sub, style: Txt.legenda.copyWith(fontSize: 11.5)),
              ]),
            ),
            Icon(sel ? Icons.check_circle_rounded : Icons.circle_outlined, color: sel ? Cor.violeta : Cor.texto3, size: 22),
          ]),
        ]),
      ),
    );
  }
}

String _quando(DateTime d) {
  final dif = DateTime.now().difference(d);
  if (dif.inMinutes < 1) return 'agora há pouco';
  if (dif.inHours < 1) return 'há ${dif.inMinutes} min';
  if (dif.inDays < 1) return 'há ${dif.inHours} h';
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}

class _Grupo extends StatelessWidget {
  final String t;
  const _Grupo(this.t);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 24, 6, 8),
        child: Text(t.toUpperCase(), style: Txt.mini.copyWith(color: Cor.violeta, letterSpacing: 1.2)),
      );
}

class _Linha extends StatelessWidget {
  final IconData icone;
  final String titulo, sub;
  final VoidCallback? aoTocar;
  final Widget? fim;
  const _Linha({required this.icone, required this.titulo, required this.sub, this.aoTocar, this.fim});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Cartao(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          raio: 18,
          aoTocar: aoTocar,
          child: Row(children: [
            Icon(icone, color: Cor.texto2, size: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(titulo, style: Txt.corpoForte),
                const SizedBox(height: 2),
                Text(sub, style: Txt.legenda),
              ]),
            ),
            fim ?? Icon(Icons.chevron_right_rounded, color: Cor.texto3),
          ]),
        ),
      );
}

class _Interruptor extends StatelessWidget {
  final IconData icone;
  final String titulo, sub;
  final bool valor;
  final ValueChanged<bool> aoMudar;
  const _Interruptor({required this.icone, required this.titulo, required this.sub, required this.valor, required this.aoMudar});
  @override
  Widget build(BuildContext context) => _Linha(
        icone: icone,
        titulo: titulo,
        sub: sub,
        aoTocar: () => aoMudar(!valor),
        fim: Switch(value: valor, onChanged: aoMudar),
      );
}

class _Escolha extends StatelessWidget {
  final IconData icone;
  final String titulo, valor;
  final List<String> opcoes;
  final ValueChanged<String> aoMudar;
  final String Function(String) rotulo;
  const _Escolha({required this.icone, required this.titulo, required this.valor, required this.opcoes, required this.aoMudar, required this.rotulo});
  @override
  Widget build(BuildContext context) => _Linha(
        icone: icone,
        titulo: titulo,
        sub: rotulo(valor),
        aoTocar: () => abrirPainel(context: context, builder: (c) => Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 8), child: Text(titulo, style: Txt.tituloM)),
              for (final o in opcoes)
                ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  selected: o == valor,
                  selectedTileColor: Cor.violeta.withValues(alpha: .14),
                  leading: Icon(o == valor ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: o == valor ? Cor.violeta : Cor.texto3),
                  title: Text(rotulo(o), style: Txt.corpoForte),
                  onTap: () {
                    aoMudar(o);
                    Navigator.pop(c);
                  },
                ),
            ]),
          ),
        ),
      );
}

// ═══════════════════════════ escolher a pasta das aulas ═══════════════════════════

class TelaEscolherPasta extends StatefulWidget {
  const TelaEscolherPasta({super.key});
  @override
  State<TelaEscolherPasta> createState() => _TelaEscolherPastaState();
}

class _TelaEscolherPastaState extends State<TelaEscolherPasta> {
  final _caminho = <(int, String)>[(0, 'Meu pCloud')];
  List<(int, String)>? _lista;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _abrir();
  }

  Future<void> _abrir() async {
    setState(() {
      _lista = null;
      _erro = null;
    });
    try {
      final l = await PCloud.i.subpastas(_caminho.last.$1);
      if (mounted) setState(() => _lista = l);
    } catch (e) {
      if (mounted) setState(() => _erro = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final atual = _caminho.last;
    return PopScope(
      canPop: _caminho.length == 1,
      onPopInvokedWithResult: (feito, _) {
        if (!feito) {
          setState(() => _caminho.removeLast());
          _abrir();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Pasta das aulas')),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Text('Entre na pasta onde estão os seus cursos e toque em "Usar esta pasta".', style: Txt.legenda),
          ),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _caminho.length,
              separatorBuilder: (_, __) => Icon(Icons.chevron_right_rounded, color: Cor.texto3, size: 18),
              itemBuilder: (_, i) => Center(
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: i == _caminho.length - 1
                      ? null
                      : () {
                          setState(() => _caminho.removeRange(i + 1, _caminho.length));
                          _abrir();
                        },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Text(_caminho[i].$2, style: Txt.corpoForte.copyWith(fontSize: 13, color: i == _caminho.length - 1 ? Cor.texto : Cor.texto2)),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: _erro != null
                ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_erro!, style: Txt.corpo, textAlign: TextAlign.center)))
                : _lista == null
                    ? const Center(child: CircularProgressIndicator())
                    : _lista!.isEmpty
                        ? Center(child: Text('Sem pastas aqui dentro.', style: Txt.legenda))
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                            itemCount: _lista!.length,
                            itemBuilder: (_, i) {
                              final p = _lista![i];
                              final cores = Cor.capa(p.$2);
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Cartao(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  raio: 18,
                                  aoTocar: () {
                                    setState(() => _caminho.add(p));
                                    _abrir();
                                  },
                                  child: Row(children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(gradient: LinearGradient(colors: cores), borderRadius: BorderRadius.circular(12)),
                                      child: const Icon(Icons.folder_rounded, color: Colors.white, size: 22),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(child: Text(p.$2, style: Txt.corpoForte)),
                                    Icon(Icons.chevron_right_rounded, color: Cor.texto3),
                                  ]),
                                ),
                              );
                            },
                          ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: BotaoDegrade(
                texto: atual.$1 == 0 ? 'Usar a conta inteira' : 'Usar "${atual.$2}"',
                icone: Icons.check_rounded,
                aoTocar: () {
                  PCloud.i.definirRaiz(atual.$1, atual.$2);
                  Navigator.of(context).popUntil((r) => r.isFirst);
                },
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
