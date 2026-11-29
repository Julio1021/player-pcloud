/// Ordem "natural": "Aula 2" vem antes de "Aula 10"; ignora maiúsculas e acentos.
int comparaNatural(String a, String b) {
  final ta = _pedacos(_simples(a)), tb = _pedacos(_simples(b));
  for (var i = 0; i < ta.length && i < tb.length; i++) {
    final x = ta[i], y = tb[i];
    final nx = int.tryParse(x), ny = int.tryParse(y);
    int c;
    if (nx != null && ny != null) {
      c = nx.compareTo(ny);
      if (c == 0) c = x.length.compareTo(y.length);
    } else {
      c = x.compareTo(y);
    }
    if (c != 0) return c;
  }
  return ta.length.compareTo(tb.length);
}

final _re = RegExp(r'\d+|\D+');
List<String> _pedacos(String s) => [for (final m in _re.allMatches(s)) m.group(0)!];

const _de = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
const _para = 'aaaaaeeeeiiiiooooouuuucn';

String _simples(String s) {
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final i = _de.indexOf(ch);
    b.write(i >= 0 ? _para[i] : ch);
  }
  return b.toString();
}

/// Para buscas: minúsculas e sem acento.
String semAcento(String s) => _simples(s);
