// Primeira tela: entrar na conta do pCloud.
import 'dart:async';

import 'package:flutter/material.dart';

import '../nativo.dart';
import '../pcloud.dart';
import '../tema.dart';
import '../widgets/comum.dart';
import 'login_site.dart';

class TelaEntrar extends StatefulWidget {
  const TelaEntrar({super.key});
  @override
  State<TelaEntrar> createState() => _TelaEntrarState();
}

class _TelaEntrarState extends State<TelaEntrar> with WidgetsBindingObserver {
  final _email = TextEditingController();
  final _senha = TextEditingController();
  final _codigo = TextEditingController();
  bool _pedeCodigo = false;
  bool _verSenha = false, _entrando = false, _comSenha = false;
  bool _esperandoSite = false;
  String? _erro;
  Timer? _espera;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _espera?.cancel();
    _email.dispose();
    _senha.dispose();
    _codigo.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed && _esperandoSite) _conferirRetorno();
  }

  Future<void> _peloSite() async {
    setState(() {
      _erro = null;
      _esperandoSite = true;
    });
    final ok = await Nativo.abrir(PCloud.urlLogin);
    if (!ok) {
      setState(() {
        _esperandoSite = false;
        _erro = 'Não consegui abrir o navegador.';
      });
      return;
    }
    final limite = DateTime.now().add(const Duration(minutes: 5));
    _espera?.cancel();
    _espera = Timer.periodic(const Duration(milliseconds: 700), (t) {
      if (DateTime.now().isAfter(limite)) {
        t.cancel();
        if (mounted) setState(() => _esperandoSite = false);
        return;
      }
      _conferirRetorno();
    });
  }

  bool _conferindo = false;
  Future<void> _conferirRetorno() async {
    if (_conferindo) return;
    _conferindo = true;
    try {
      final link = await Nativo.retornoLogin();
      if (link == null) return;
      _espera?.cancel();
      setState(() => _entrando = true);
      await PCloud.i.entrarRetorno(link);
    } on PCloudErro catch (e) {
      if (mounted) setState(() => _erro = e.msg);
    } catch (_) {
      if (mounted) setState(() => _erro = 'Não consegui concluir o login. Tente de novo.');
    } finally {
      _conferindo = false;
      if (mounted && _entrando) {
        setState(() {
          _entrando = false;
          _esperandoSite = false;
        });
      }
    }
  }

  Future<void> _entrarSenha() async {
    final e = _email.text.trim(), s = _senha.text;
    if (!e.contains('@') || s.isEmpty) {
      setState(() => _erro = 'Preencha o e-mail e a senha.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _entrando = true;
      _erro = null;
    });
    try {
      if (_pedeCodigo) {
        await PCloud.i.entrarCodigo(_codigo.text);
      } else {
        await PCloud.i.entrarSenha(e, s);
      }
    } on PCloudErro catch (x) {
      if (mounted) {
        setState(() {
          _erro = x.msg;
          if (x.codigo == 2297 || x.codigo == 1022) _pedeCodigo = true;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _erro = 'Não consegui entrar. Verifique a internet.');
    } finally {
      if (mounted) setState(() => _entrando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: FundoAurora(
        intensidade: 1.25,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const _Logo(),
                  const SizedBox(height: 28),
                  Text('Suas videoaulas,\ndo seu jeito.', style: Txt.titulo),
                  const SizedBox(height: 10),
                  Text('Assista ao que está no seu pCloud com a tela apagada, em qualquer velocidade e do ponto onde parou.',
                      style: Txt.corpo.copyWith(color: Cor.texto2)),
                  const SizedBox(height: 22),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    Selo('Toca em segundo plano', icone: Icons.headphones_rounded, cor: Cor.texto),
                    Selo('Troca de qualidade', icone: Icons.hd_rounded, cor: Cor.texto),
                    Selo('Continua de onde parou', icone: Icons.bookmark_rounded, cor: Cor.texto),
                  ]),
                  const SizedBox(height: 32),
                  if (_esperandoSite && !_entrando)
                    Cartao(
                      padding: const EdgeInsets.all(16),
                      child: Row(children: [
                        const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4)),
                        const SizedBox(width: 14),
                        Expanded(child: Text('Entre no pCloud que abriu no navegador e toque em "Permitir".', style: Txt.corpo.copyWith(fontSize: 13.5))),
                        TextButton(
                          onPressed: () {
                            _espera?.cancel();
                            setState(() => _esperandoSite = false);
                          },
                          child: const Text('Cancelar'),
                        ),
                      ]),
                    )
                  else
                    BotaoDegrade(
                      texto: 'Entrar no pCloud',
                      icone: Icons.cloud_rounded,
                      carregando: _entrando && !_comSenha,
                      aoTocar: _entrando
                          ? null
                          : () => Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const TelaLoginSite())),
                    ),
                  const SizedBox(height: 6),
                  Center(
                    child: Text('Recomendado · aceita verificação em duas etapas e libera a troca de qualidade',
                        textAlign: TextAlign.center, style: Txt.legenda.copyWith(fontSize: 11.5, color: Cor.texto3)),
                  ),
                  Center(
                    child: TextButton(
                      onPressed: _entrando ? null : _peloSite,
                      child: Text('Entrar pelo navegador (sem troca de qualidade)', style: Txt.legenda.copyWith(color: Cor.violeta)),
                    ),
                  ),
                  const SizedBox(height: 6),
                  AnimatedCrossFade(
                    duration: const Duration(milliseconds: 260),
                    crossFadeState: _comSenha ? CrossFadeState.showSecond : CrossFadeState.showFirst,
                    firstChild: Center(
                      child: TextButton.icon(
                        onPressed: () => setState(() => _comSenha = true),
                        icon: const Icon(Icons.mail_outline_rounded, size: 18),
                        label: const Text('Entrar com e-mail e senha'),
                      ),
                    ),
                    secondChild: Column(children: [
                      Row(children: [
                        const Expanded(child: Divider()),
                        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('ou com e-mail e senha', style: Txt.legenda)),
                        const Expanded(child: Divider()),
                      ]),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(labelText: 'E-mail do pCloud', prefixIcon: Icon(Icons.alternate_email_rounded)),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _senha,
                        obscureText: !_verSenha,
                        autofillHints: const [AutofillHints.password],
                        onSubmitted: (_) => _entrarSenha(),
                        decoration: InputDecoration(
                          labelText: 'Senha',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            icon: Icon(_verSenha ? Icons.visibility_off_rounded : Icons.visibility_rounded),
                            onPressed: () => setState(() => _verSenha = !_verSenha),
                          ),
                        ),
                      ),
                      if (_pedeCodigo) ...[
                        const SizedBox(height: 12),
                        TextField(
                          controller: _codigo,
                          autofocus: true,
                          keyboardType: TextInputType.number,
                          autofillHints: const [AutofillHints.oneTimeCode],
                          onSubmitted: (_) => _entrarSenha(),
                          decoration: const InputDecoration(labelText: 'Código de verificação', prefixIcon: Icon(Icons.verified_user_outlined)),
                        ),
                      ],
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: Cor.violeta),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                          ),
                          onPressed: _entrando ? null : _entrarSenha,
                          child: _entrando
                              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2))
                              : Text(_pedeCodigo ? 'Confirmar código' : 'Entrar', style: Txt.corpoForte.copyWith(color: Cor.texto)),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text('A senha não fica guardada: o pCloud dá ao app uma chave de acesso que fica só neste celular.',
                          textAlign: TextAlign.center, style: Txt.legenda.copyWith(fontSize: 11.5, color: Cor.texto3)),
                    ]),
                  ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: _erro == null
                        ? const SizedBox(height: 0)
                        : Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: Cartao(
                              cor: Cor.erro.withValues(alpha: .1),
                              padding: const EdgeInsets.all(14),
                              child: Row(children: [
                                Icon(Icons.error_outline_rounded, color: Cor.erro, size: 20),
                                const SizedBox(width: 10),
                                Expanded(child: Text(_erro!, style: Txt.corpo.copyWith(fontSize: 13.5))),
                              ]),
                            ),
                          ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();
  @override
  Widget build(BuildContext context) => Row(children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            gradient: Cor.degrade,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [BoxShadow(color: Cor.violeta.withValues(alpha: .55), blurRadius: 28, offset: const Offset(0, 10))],
          ),
          child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 36),
        ),
        const SizedBox(width: 14),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Minhas Aulas', style: Txt.tituloM),
          Text('player para o pCloud', style: Txt.legenda),
        ]),
      ]);
}
