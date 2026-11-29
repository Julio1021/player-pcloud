// Onde a pessoa parou em cada aula, o que já assistiu, e as preferências do app.
// Fica tudo só no celular.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pcloud.dart';
import 'tema.dart';

class Marca {
  final int id;
  int pos, dur; // milissegundos
  bool vista;
  int quando; // última vez que tocou
  Marca(this.id, {this.pos = 0, this.dur = 0, this.vista = false, this.quando = 0});

  double get fracao => vista ? 1 : (dur <= 0 ? 0 : (pos / dur).clamp(0.0, 1.0).toDouble());
  Duration get falta => Duration(milliseconds: (dur - pos) < 0 ? 0 : dur - pos);

  Map<String, dynamic> get json => {'p': pos, 'd': dur, if (vista) 'v': 1, 'q': quando};
  factory Marca.json(int id, Map m) => Marca(id,
      pos: (m['p'] as num? ?? 0).toInt(),
      dur: (m['d'] as num? ?? 0).toInt(),
      vista: m['v'] == 1,
      quando: (m['q'] as num? ?? 0).toInt());
}

class Progresso extends ChangeNotifier {
  Progresso._();
  static final Progresso i = Progresso._();

  final Map<int, Marca> _m = {};
  final Set<int> _converter = {}; // vídeos a tocar sempre pela versão convertida (corrigir áudio)
  bool carregado = false;

  Future<void> carregar() async {
    if (carregado) return;
    final sp = await SharedPreferences.getInstance();
    try {
      final s = sp.getString('prog');
      if (s != null) {
        (jsonDecode(s) as Map).forEach((k, v) => _m[int.parse('$k')] = Marca.json(int.parse('$k'), v as Map));
      }
      for (final x in (jsonDecode(sp.getString('conv') ?? '[]') as List)) {
        _converter.add((x as num).toInt());
      }
    } catch (_) {}
    await Ajustes.i.carregar();
    carregado = true;
    notifyListeners();
  }

  bool deveConverter(int id) => _converter.contains(id);
  Future<void> forcarConverter(int id, bool v) async {
    if (v) {
      _converter.add(id);
    } else {
      _converter.remove(id);
    }
    final sp = await SharedPreferences.getInstance();
    await sp.setString('conv', jsonEncode(_converter.toList()));
    notifyListeners();
  }

  Future<void> _salvar() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString('prog', jsonEncode({for (final e in _m.entries) '${e.key}': e.value.json}));
  }

  Marca? de(int id) => _m[id];
  Map<int, Marca> get todas => Map.of(_m);
  bool vista(int id) => _m[id]?.vista ?? false;
  double fracao(int id) => _m[id]?.fracao ?? 0;

  /// Onde retomar (volta 3 s para pegar o contexto; do início se já viu ou faltava pouco).
  Duration retomar(int id) {
    final m = _m[id];
    if (m == null || m.vista || m.pos < 5000) return Duration.zero;
    if (m.dur > 0 && m.dur - m.pos < 8000) return Duration.zero;
    return Duration(milliseconds: m.pos > 3000 ? m.pos - 3000 : 0);
  }

  DateTime? _ultimoSalvo;

  void posicao(int id, Duration pos, Duration dur, {bool forcar = false}) {
    if (dur.inMilliseconds <= 0) return;
    // ignora durações minúsculas (player que falhou reporta algo como 12s) para não gravar duração falsa
    if (dur.inMilliseconds < 5000) return;
    final atual = _m[id];
    // a duração de um vídeo não encolhe: se já temos uma bem maior, não deixa um valor quebrado sobrescrever
    if (atual != null && atual.dur > 20000 && dur.inMilliseconds < atual.dur ~/ 3) {
      atual.pos = pos.inMilliseconds;
      atual.quando = DateTime.now().millisecondsSinceEpoch;
      return;
    }
    final m = _m.putIfAbsent(id, () => Marca(id));
    m.pos = pos.inMilliseconds;
    m.dur = dur.inMilliseconds;
    m.quando = DateTime.now().millisecondsSinceEpoch;
    if (!m.vista && m.pos >= m.dur * 0.93) m.vista = true;
    final agora = DateTime.now();
    if (forcar || _ultimoSalvo == null || agora.difference(_ultimoSalvo!) > const Duration(seconds: 5)) {
      _ultimoSalvo = agora;
      _salvar();
      notifyListeners();
    }
  }

  void marcarVista(int id, bool v) {
    final m = _m.putIfAbsent(id, () => Marca(id));
    m.vista = v;
    if (!v) m.pos = 0;
    m.quando = DateTime.now().millisecondsSinceEpoch;
    _salvar();
    notifyListeners();
  }

  void marcarPasta(Pasta p, bool v) {
    for (final a in p.todasMidias) {
      final m = _m.putIfAbsent(a.id, () => Marca(a.id));
      m.vista = v;
      if (!v) m.pos = 0;
    }
    _salvar();
    notifyListeners();
  }

  /// Aulas começadas e não terminadas, da mais recente para a mais antiga.
  List<Marca> continuar() {
    final l = _m.values.where((m) => !m.vista && m.pos > 10000 && (m.dur == 0 || m.dur - m.pos > 8000)).toList()
      ..sort((a, b) => b.quando.compareTo(a.quando));
    return l;
  }

  /// A última aula tocada (vista ou não).
  Marca? ultima() {
    Marca? r;
    for (final m in _m.values) {
      if (r == null || m.quando > r.quando) r = m;
    }
    return r;
  }

  void marcarLista(List<Arquivo> l, bool v) {
    for (final a in l) {
      final m = _m.putIfAbsent(a.id, () => Marca(a.id));
      m.vista = v;
      if (!v) m.pos = 0;
    }
    _salvar();
    notifyListeners();
  }

  /// Ordem escolhida para um álbum do VK (true = por nome).
  Future<bool?> ordemVk(String chave) async => (await SharedPreferences.getInstance()).getBool('vk.ordem.$chave');
  Future<void> definirOrdemVk(String chave, bool porNome) async =>
      (await SharedPreferences.getInstance()).setBool('vk.ordem.$chave', porNome);

  int vistasEm(Pasta p) => p.todasMidias.where((a) => vista(a.id)).length;

  /// Progresso da pasta, pesando pela duração quando conhecida.
  double fracaoPasta(Pasta p) {
    final l = p.todasMidias;
    if (l.isEmpty) return 0;
    var s = 0.0;
    for (final a in l) {
      s += fracao(a.id);
    }
    return s / l.length;
  }

  /// Próxima aula a assistir numa pasta (a primeira não vista, na ordem).
  Arquivo? proximaEm(Pasta p) {
    for (final a in p.todasMidias) {
      if (!vista(a.id)) return a;
    }
    return null;
  }

  void usarExemplos(Map<int, Marca> m) {
    _m
      ..clear()
      ..addAll(m);
    carregado = true;
    notifyListeners();
  }
}

/// Qualidade escolhida: 'auto', 'original' ou a altura ('720', '480', '360', '240').
class Ajustes extends ChangeNotifier {
  Ajustes._();
  static final Ajustes i = Ajustes._();

  String qualidadeWifi = 'auto';
  String qualidadeDados = '480';
  double velocidade = 1.0;
  bool proximaAuto = true;
  bool janelaAoSair = true; // ao sair do app: janela flutuante (senão, continua só o áudio)
  bool lembrarVelocidade = true;
  int pulo = 10; // segundos do toque duplo
  String tema = 'azul'; // 'azul' (azul royal) ou 'laranja' (laranja/cinza) — ambos claros

  Future<void> carregar() async {
    final sp = await SharedPreferences.getInstance();
    qualidadeWifi = sp.getString('aj.qw') ?? qualidadeWifi;
    qualidadeDados = sp.getString('aj.qd') ?? qualidadeDados;
    final t0 = sp.getString('aj.tema');
    if (t0 != null && !temas.containsKey(t0)) await sp.setString('aj.tema', 'azul'); // migra temas antigos (menta/aurora)
    velocidade = sp.getDouble('aj.vel') ?? velocidade;
    proximaAuto = sp.getBool('aj.prox') ?? proximaAuto;
    janelaAoSair = sp.getBool('aj.pip') ?? janelaAoSair;
    lembrarVelocidade = sp.getBool('aj.lvel') ?? lembrarVelocidade;
    pulo = sp.getInt('aj.pulo') ?? pulo;
    tema = sp.getString('aj.tema') ?? tema;
    Cor.p = temas[tema] ?? paletaAzul;
  }

  Future<void> mudar(void Function(Ajustes a) f) async {
    f(this);
    Cor.p = temas[tema] ?? paletaAzul;
    notifyListeners();
    final sp = await SharedPreferences.getInstance();
    await sp.setString('aj.qw', qualidadeWifi);
    await sp.setString('aj.qd', qualidadeDados);
    await sp.setDouble('aj.vel', velocidade);
    await sp.setBool('aj.prox', proximaAuto);
    await sp.setBool('aj.pip', janelaAoSair);
    await sp.setBool('aj.lvel', lembrarVelocidade);
    await sp.setInt('aj.pulo', pulo);
    await sp.setString('aj.tema', tema);
  }
}

String nomeQualidade(String q) => switch (q) {
      'auto' => 'Automática',
      'original' => 'Original',
      _ => '${q}p',
    };
