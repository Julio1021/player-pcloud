// O "motor" do player: abre a aula, troca a qualidade sem perder o ponto,
// velocidade, próxima aula, timer para desligar, progresso e a notificação.
import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';

import 'biblioteca.dart';
import 'nativo.dart';
import 'pcloud.dart';
import 'progresso.dart';
import 'servico.dart';
import 'vk.dart';

class Reprodutor extends ChangeNotifier {
  Reprodutor._() {
    final s = servico;
    if (s != null) {
      s.aoTocar = tocar;
      s.aoPausar = pausar;
      s.aoIr = ir;
      s.aoPular = pular;
      s.aoProxima = proxima;
      s.aoAnterior = anterior;
      s.aoVelocidade = definirVelocidade;
      s.aoParar = fechar;
    }
  }
  static final Reprodutor i = Reprodutor._();

  Arquivo? atual;
  List<Arquivo> fila = const [];
  VideoPlayerController? ctrl;

  /// O que a pessoa escolheu ('auto', 'original', '720'...) e o que está tocando de fato.
  String escolha = 'auto';
  String tocandoEm = 'original';

  double velocidade = 1.0;
  bool carregando = false;
  bool trocandoQualidade = false;
  String? erro;
  String? aviso; // mensagem curta para mostrar (ex.: mudou a qualidade sozinho)

  /// Contagem para a próxima aula (null = não está contando).
  int? contagem;
  Timer? _contador;

  /// Timer para desligar.
  DateTime? dormirEm;
  bool dormirNoFim = false;
  Timer? _dormir;

  bool _velTemp = false;
  bool _terminou = false;
  int _tentativas = 0;
  int _geracao = 0; // descarta aberturas antigas se a pessoa trocar rápido

  // Valores de exemplo (prints): sem vídeo de verdade.
  Duration? demoPos, demoDur;
  bool demoTocando = false;

  bool get ativo => atual != null;
  int get indice => atual == null ? -1 : fila.indexWhere((a) => a.id == atual!.id);
  Arquivo? get seguinte {
    final x = indice;
    return x >= 0 && x + 1 < fila.length ? fila[x + 1] : null;
  }

  Arquivo? get previa {
    final x = indice;
    return x > 0 ? fila[x - 1] : null;
  }

  VideoPlayerValue? get _v => ctrl?.value;
  bool get pronto => demoDur != null || (_v?.isInitialized ?? false);
  bool get tocando => demoDur != null ? demoTocando : (_v?.isPlaying ?? false);
  bool get buffering => carregando || trocandoQualidade || (_v?.isBuffering ?? false);
  Duration get posicao => demoPos ?? _v?.position ?? Duration.zero;
  Duration get duracao {
    final d = demoDur ?? _v?.duration ?? Duration.zero;
    return d > Duration.zero ? d : (atual?.duracaoD ?? Duration.zero);
  }

  Duration get bufferFim {
    if (demoDur != null) return (demoPos ?? Duration.zero) + const Duration(minutes: 3);
    final b = _v?.buffered ?? const [];
    var fim = Duration.zero;
    for (final r in b) {
      if (r.end > fim) fim = r.end;
    }
    return fim;
  }

  double get proporcao {
    final v = _v;
    if (v != null && v.isInitialized && v.aspectRatio > 0 && v.size.width > 0) return v.aspectRatio;
    return atual?.proporcao ?? 16 / 9;
  }

  /// Qualidades que fazem sentido para o arquivo atual.
  List<String> get qualidades {
    final a = atual;
    if (a == null || a.audio) return const ['original'];
    if (a.doVk) {
      final hs = a.alturas.isNotEmpty ? a.alturas : const [720, 480, 360, 240, 144];
      return ['auto', for (final h in hs) '$h'];
    }
    final alt = a.altura;
    return ['auto', 'original', for (final h in const ['720', '480', '360', '240', '144']) if (alt == 0 || int.parse(h) < alt) h];
  }

  /// Texto curto da qualidade atual ("Auto · 720p", "Original").
  String get rotuloQualidade {
    final base = tocandoEm == 'original'
        ? (atual != null && atual!.altura > 0 ? '${atual!.altura}p' : 'Original')
        : '${tocandoEm}p';
    return escolha == 'auto' ? 'Auto · $base' : base;
  }

  // ───────────────────────── abrir ─────────────────────────

  Future<void> abrir(Arquivo a, List<Arquivo> lista, {Duration? inicio}) async {
    final g = ++_geracao;
    _cancelarContagem();
    _terminou = false;
    _tentativas = 0;
    erro = null;
    aviso = null;
    final velho = ctrl;
    ctrl = null;
    velho?.removeListener(_mudou);
    if (atual != null && velho != null && velho.value.isInitialized) {
      Progresso.i.posicao(atual!.id, velho.value.position, velho.value.duration, forcar: true);
    }
    await velho?.dispose();

    atual = a;
    fila = lista.isEmpty ? [a] : lista;
    if (a.doVk) Vk.i.lembrar(a);
    escolha = 'auto';
    velocidade = Ajustes.i.velocidade;
    carregando = true;
    notifyListeners();
    _mostrarNaNotificacao();

    final q = await _resolver('auto');
    if (g != _geracao) return;
    await _carregar(q, inicio ?? Progresso.i.retomar(a.id), tocarDepois: true, geracao: g);
  }

  /// Transforma 'auto' na qualidade de verdade, pela rede (Wi-Fi ou dados).
  Future<String> _resolver(String e) async {
    final a = atual;
    if (a == null || a.audio) return 'original';
    if (a.doVk) return _resolverVk(a, e);
    var q = e;
    if (q == 'auto') {
      final rede = await Nativo.rede();
      q = rede == 'mobile' ? Ajustes.i.qualidadeDados : Ajustes.i.qualidadeWifi;
      if (q == 'auto') q = rede == 'mobile' ? '480' : 'original';
    }
    if (q != 'original' && a.altura > 0 && int.parse(q) >= a.altura) q = 'original';
    // só quando VOCÊ pediu "corrigir áudio" neste vídeo: usa a versão convertida (com som),
    // na melhor qualidade que o pCloud tiver (não rebaixa para 480).
    if (q == 'original' && Progresso.i.deveConverter(a.id)) {
      q = a.altura > 0 ? '${a.altura}' : '1080';
    }
    return q;
  }

  /// VK: escolhe uma das alturas que o vídeo tem (a mais alta que não passe do pedido).
  Future<String> _resolverVk(Arquivo a, String e) async {
    var alvo = 1080;
    if (e == 'auto') {
      final rede = await Nativo.rede();
      final q = rede == 'mobile' ? Ajustes.i.qualidadeDados : Ajustes.i.qualidadeWifi;
      alvo = switch (q) {
        'original' => 1080,
        'auto' => rede == 'mobile' ? 480 : 1080,
        _ => int.tryParse(q) ?? 720,
      };
    } else {
      alvo = int.tryParse(e) ?? 720;
    }
    final hs = [...a.alturas]..sort((x, y) => y.compareTo(x));
    if (hs.isEmpty) return '$alvo';
    return '${hs.firstWhere((h) => h <= alvo, orElse: () => hs.last)}';
  }

  /// Abre a qualidade pedida já pronta para tocar. Para as convertidas tenta, em ordem:
  /// HLS do pCloud, HLS sem limite de taxa e as versões prontas do pCloud (getvideolinks).
  Future<VideoPlayerController> _preparar(String q) async {
    final a = atual!;
    if (a.doVk && a.externo) {
      throw _Falha('este vídeo fica em outro site (${a.linkExterno}); abra pelo navegador');
    }
    final tentativas = <Future<Link> Function()>[
      if (a.doVk) ...[
        () => Vk.i.link(a, int.tryParse(q) ?? 720),
        () {
          Vk.i.esquecerLinks(a);
          return Vk.i.link(a, int.tryParse(q) ?? 720);
        },
        () => Vk.i.linkHls(a),
      ] else if (q == 'original')
        () => PCloud.i.linkOriginal(a),
      if (!a.doVk && q != 'original') ...[
        // versão já convertida pelo pCloud (progressiva): mais fluida, sem engasgo
        () => PCloud.i.linkVariante(a, int.parse(q)),
        // HLS (conversão ao vivo): só se não houver a pronta
        () => PCloud.i.linkConvertido(a, int.parse(q)),
        () => PCloud.i.linkConvertido(a, int.parse(q), simples: true),
        // último recurso: HLS deixando o pCloud escolher tudo (bom para MKV/H.265)
        () => PCloud.i.linkConvertidoAuto(a),
      ],
    ];
    final erros = <String>[];
    for (final t in tentativas) {
      VideoPlayerController? c;
      try {
        final l = await t();
        c = _criar(l);
        await c.initialize().timeout(const Duration(seconds: 25));
        return c;
      } catch (e) {
        await c?.dispose();
        erros.add(_curto(e));
      }
    }
    throw _Falha(erros.join(' / '));
  }

  static String _curto(Object e) {
    var s = e is PCloudErro ? e.msg : (e is VkErro ? e.msg : (e is TimeoutException ? 'demorou demais' : '$e'));
    s = s.replaceAll(RegExp(r'^(PlatformException|Exception)\(?'), '').replaceAll('\n', ' ');
    return s.length > 90 ? '${s.substring(0, 90)}…' : s;
  }

  VideoPlayerController _criar(Link l) => VideoPlayerController.networkUrl(
        l.url,
        formatHint: l.hls ? VideoFormat.hls : null,
        videoPlayerOptions: VideoPlayerOptions(allowBackgroundPlayback: true),
      );

  Future<void> _carregar(String q, Duration inicio, {required bool tocarDepois, required int geracao}) async {
    VideoPlayerController? c;
    try {
      c = await _preparar(q);
      if (geracao != _geracao) {
        await c.dispose();
        return;
      }
      if (inicio > Duration.zero) await c.seekTo(inicio);
      await c.setPlaybackSpeed(velocidade);
      c.addListener(_mudou);
      ctrl = c;
      tocandoEm = q;
      carregando = false;
      erro = null;
      if (tocarDepois) await c.play();
      notifyListeners();
      _mostrarNaNotificacao();
      _atualizarJanela();
    } catch (e) {
      await c?.dispose();
      if (geracao != _geracao) return;
      // o original pode estar num formato que o celular não abre: tenta a versão convertida
      if (q == 'original' && atual != null && atual!.video && !atual!.doVk && _tentativas < 2) {
        _tentativas++;
        aviso = 'Não deu para abrir o arquivo original. Usando a versão convertida (720p).';
        await _carregar('720', inicio, tocarDepois: tocarDepois, geracao: geracao);
        return;
      }
      carregando = false;
      final detalhe = '$e'.toLowerCase();
      if (e is PCloudErro) {
        erro = e.msg;
      } else if (detalhe.contains('source error') || detalhe.contains('não tem versões')) {
        // original que o Android não decodifica e o pCloud não converte (formato/codec)
        erro = 'Este vídeo está num formato que o aparelho não consegue abrir, e o pCloud não tem uma versão convertida dele.';
      } else {
        erro = 'Não consegui abrir esta aula. Verifique a internet e tente de novo.';
      }
      notifyListeners();
      _enviarEstado();
    }
  }

  Future<void> tentarDeNovo() async {
    final a = atual;
    if (a == null) return;
    final pos = posicao;
    erro = null;
    carregando = true;
    _tentativas = 0;
    notifyListeners();
    final g = ++_geracao;
    final velho = ctrl;
    ctrl = null;
    velho?.removeListener(_mudou);
    await velho?.dispose();
    await _carregar(await _resolver(escolha), pos > Duration.zero ? pos : Progresso.i.retomar(a.id), tocarDepois: true, geracao: g);
  }

  /// Troca a qualidade no meio da aula: continua do mesmo ponto.
  Future<void> mudarQualidade(String e) async {
    final a = atual;
    final velho = ctrl;
    if (a == null) return;
    escolha = e;
    final q = await _resolver(e);
    if (q == tocandoEm && velho != null && erro == null) {
      notifyListeners();
      return;
    }
    final g = ++_geracao;
    final pos = velho?.value.position ?? Progresso.i.retomar(a.id);
    final tocava = velho?.value.isPlaying ?? true;
    trocandoQualidade = true;
    notifyListeners();
    VideoPlayerController? c;
    try {
      c = await _preparar(q);
      if (g != _geracao) {
        await c.dispose();
        return;
      }
      // pega a posição de novo: o vídeo antigo continuou tocando enquanto o novo carregava
      final agora = velho?.value.position ?? pos;
      await c.seekTo(agora);
      await c.setPlaybackSpeed(velocidade);
      c.addListener(_mudou);
      if (tocava) await c.play();
      velho?.removeListener(_mudou);
      ctrl = c;
      tocandoEm = q;
      erro = null;
      trocandoQualidade = false;
      notifyListeners();
      await velho?.dispose();
      _atualizarJanela();
    } catch (e) {
      await c?.dispose();
      if (g != _geracao) return;
      trocandoQualidade = false;
      aviso = 'Não consegui abrir em ${nomeQualidade(q)}${e is _Falha && e.detalhe.isNotEmpty ? ': ${e.detalhe}' : '.'}';
      escolha = tocandoEm;
      notifyListeners();
    }
  }

  // ───────────────────────── andamento ─────────────────────────

  DateTime _ultimoEstado = DateTime(2000);
  bool _tocavaAntes = false;

  void _mudou() {
    final v = ctrl?.value;
    final a = atual;
    if (v == null || a == null) return;
    if (v.hasError && erro == null && !carregando) {
      // link expirado ou rede caiu: tenta reabrir do mesmo ponto
      if (_tentativas < 2) {
        _tentativas++;
        tentarDeNovo();
        return;
      }
      erro = 'A reprodução parou. Toque para tentar de novo.';
      notifyListeners();
      return; // não salva posição/duração de um player com erro (evita duração falsa)
    }
    if (v.isInitialized && v.duration > Duration.zero) {
      Progresso.i.posicao(a.id, v.position, v.duration);
      final fim = !v.isPlaying && v.position >= v.duration - const Duration(milliseconds: 500);
      if (fim && !_terminou) {
        _terminou = true;
        Progresso.i.posicao(a.id, v.duration, v.duration, forcar: true);
        _acabou();
      } else if (!fim && v.position < v.duration - const Duration(seconds: 2)) {
        _terminou = false;
      }
    }
    if (v.isPlaying != _tocavaAntes) {
      _tocavaAntes = v.isPlaying;
      Nativo.telaLigada(v.isPlaying && a.video);
      _atualizarJanela();
      _enviarEstado();
    } else if (DateTime.now().difference(_ultimoEstado) > const Duration(seconds: 2)) {
      _enviarEstado();
    }
    notifyListeners();
  }

  void _acabou() {
    if (dormirNoFim) {
      dormirNoFim = false;
      dormirEm = null;
      notifyListeners();
      return;
    }
    if (Ajustes.i.proximaAuto && seguinte != null) {
      contagem = 5;
      _contador?.cancel();
      _contador = Timer.periodic(const Duration(seconds: 1), (t) {
        final c = (contagem ?? 0) - 1;
        if (c <= 0) {
          t.cancel();
          contagem = null;
          proxima();
        } else {
          contagem = c;
          notifyListeners();
        }
      });
      notifyListeners();
    }
  }

  void _cancelarContagem() {
    _contador?.cancel();
    _contador = null;
    contagem = null;
  }

  void cancelarProxima() {
    _cancelarContagem();
    notifyListeners();
  }

  // ───────────────────────── controles ─────────────────────────

  Future<void> tocar() async {
    if (demoDur != null) {
      demoTocando = true;
      notifyListeners();
      return;
    }
    final c = ctrl;
    if (c == null) return;
    if (c.value.position >= c.value.duration - const Duration(milliseconds: 500)) await c.seekTo(Duration.zero);
    _cancelarContagem();
    await c.play();
  }

  Future<void> pausar() async {
    if (demoDur != null) {
      demoTocando = false;
      notifyListeners();
      return;
    }
    await ctrl?.pause();
    final a = atual, c = ctrl;
    if (a != null && c != null && c.value.isInitialized) Progresso.i.posicao(a.id, c.value.position, c.value.duration, forcar: true);
  }

  Future<void> alternar() => tocando ? pausar() : tocar();

  Future<void> ir(Duration p) async {
    final c = ctrl;
    if (c == null) return;
    var d = p;
    if (d < Duration.zero) d = Duration.zero;
    if (duracao > Duration.zero && d > duracao) d = duracao;
    _cancelarContagem();
    await c.seekTo(d);
    _enviarEstado();
  }

  Future<void> pular(int segundos) => ir(posicao + Duration(seconds: segundos));

  Future<void> definirVelocidade(double v) async {
    velocidade = v;
    await ctrl?.setPlaybackSpeed(v);
    if (Ajustes.i.lembrarVelocidade) Ajustes.i.mudar((a) => a.velocidade = v);
    notifyListeners();
    _enviarEstado();
  }

  /// Segurar na tela: 2x enquanto o dedo estiver lá.
  Future<void> velocidadeTemporaria(bool ligar) async {
    if (ligar == _velTemp) return;
    _velTemp = ligar;
    await ctrl?.setPlaybackSpeed(ligar ? 2.0 : velocidade);
    notifyListeners();
  }

  bool get velocidadeDupla => _velTemp;

  Future<void> proxima() async {
    final s = seguinte;
    if (s != null) await abrir(s, fila);
  }

  Future<void> anterior() async {
    // como nos players de música: se já passou de 5 s, volta ao começo
    if (posicao > const Duration(seconds: 5) || previa == null) {
      await ir(Duration.zero);
      return;
    }
    await abrir(previa!, fila);
  }

  void dormir(Duration? d, {bool noFim = false}) {
    _dormir?.cancel();
    dormirNoFim = noFim;
    dormirEm = d == null ? null : DateTime.now().add(d);
    if (d != null) {
      _dormir = Timer(d, () {
        dormirEm = null;
        pausar();
        notifyListeners();
      });
    }
    notifyListeners();
  }

  void limparAviso() => aviso = null;

  /// Para vídeos do pCloud que saem mudos: passa a usar sempre a versão convertida (com som).
  Future<void> corrigirAudio() async {
    final a = atual;
    if (a == null || a.doVk) return;
    await Progresso.i.forcarConverter(a.id, true);
    final pos = posicao;
    aviso = 'Trocando para a versão com som…';
    await abrir(a, fila, inicio: pos);
  }

  bool get audioCorrigido => atual != null && Progresso.i.deveConverter(atual!.id);

  void redesenhar() => notifyListeners();

  /// Para tudo e tira a notificação.
  Future<void> fechar() async {
    _geracao++;
    _cancelarContagem();
    _dormir?.cancel();
    dormirEm = null;
    final c = ctrl;
    final a = atual;
    if (a != null && c != null && c.value.isInitialized) Progresso.i.posicao(a.id, c.value.position, c.value.duration, forcar: true);
    ctrl = null;
    atual = null;
    c?.removeListener(_mudou);
    await c?.dispose();
    Nativo.telaLigada(false);
    Nativo.janelaAuto(false, 16 / 9);
    servico?.parado();
    notifyListeners();
  }

  // ───────────────────────── notificação e janela ─────────────────────────

  void _mostrarNaNotificacao() {
    final s = servico, a = atual;
    if (s == null || a == null) return;
    final curso = nomeCurso(a);
    final capa = capaDe(a);
    s.mediaItem.add(MediaItem(
      id: '${a.id}',
      title: a.titulo,
      album: curso.isEmpty ? 'Minhas Aulas' : curso,
      artist: a.doVk ? 'VK' : nomePasta(a),
      duration: duracao > Duration.zero ? duracao : null,
      artUri: capa == null ? null : Uri.parse(capa),
    ));
    _enviarEstado();
  }

  void _enviarEstado() {
    final s = servico;
    if (s == null || atual == null) return;
    _ultimoEstado = DateTime.now();
    s.estado(
      tocando: tocando,
      carregando: buffering,
      posicao: posicao,
      buffer: bufferFim,
      velocidade: velocidade,
      temProxima: seguinte != null,
      temAnterior: true,
      fim: _terminou && contagem == null,
    );
    // a duração só aparece depois que o vídeo abre: atualiza a notificação
    final m = s.mediaItem.value;
    if (m != null && m.duration == null && duracao > Duration.zero) s.mediaItem.add(m.copyWith(duration: duracao));
  }

  void _atualizarJanela() {
    final a = atual;
    Nativo.janelaAuto(a != null && a.video && tocando && Ajustes.i.janelaAoSair, proporcao);
  }
}

class _Falha implements Exception {
  final String detalhe;
  _Falha(this.detalhe);
  @override
  String toString() => detalhe;
}
