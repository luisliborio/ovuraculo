import 'dart:math' as math;

import 'ciclos.dart';

/// O modelo do oráculo.
///
/// **Duração do ciclo.** Começa com o que se sabe das mulheres em geral e se
/// ajusta aos ciclos dela a cada menstruação (modelo bayesiano normal com
/// média e variação desconhecidas). O ponto de partida vem de Bull e outros,
/// "Real-world menstrual cycle characteristics of more than 600,000 menstrual
/// cycles", 2019 (https://pmc.ncbi.nlm.nih.gov/articles/PMC6710244/): ciclo de
/// 29,3 dias, desvio de 5,2 no total e perto de 3,6 dentro da mesma mulher.
///
/// **Ovulação.** Só com datas ela não é observada: é estimada contando para
/// trás, a partir da próxima menstruação, a duração da fase lútea do estudo.
///
/// O resultado é a probabilidade de cada dia. Não serve para evitar gravidez.

// Ponto de partida: vale um pouco menos que 1 ciclo para a média (valor que faz
// as faixas acertarem o que prometem em mulheres simuladas; veja os testes), e
// a variação típica é incerta o bastante para se ajustar rápido.
const _media0 = 29.3, _forca0 = .7, _a0 = 2.0, _b0 = 13.0;

/// Só os ciclos mais recentes, porque o corpo muda com o tempo.
const _maximoDeCiclos = 12;

/// Fase lútea (média do estudo por duração do ciclo) e seu desvio.
double _lutea(int ciclo) => switch (ciclo) {
  <= 20 => 8.0,
  <= 24 => 11.0,
  <= 30 => 12.4,
  _ => 12.9,
};
const _desvioLutea = 2.4;

/// Probabilidade de cada valor inteiro (somam 1).
typedef Distribuicao = Map<int, double>;

Distribuicao _normalizar(Distribuicao d) {
  final total = d.values.fold(0.0, (a, b) => a + b);
  return {for (final e in d.entries) e.key: e.value / total};
}

/// Probabilidade de cada duração do próximo ciclo, dadas as anteriores.
Distribuicao duracaoDoProximo(List<int> anteriores) {
  final x = anteriores.length > _maximoDeCiclos
      ? anteriores.sublist(anteriores.length - _maximoDeCiclos)
      : anteriores;
  final n = x.length;
  final media = n == 0 ? 0.0 : x.reduce((a, b) => a + b) / n;
  final desvios = x.fold(0.0, (s, v) => s + (v - media) * (v - media));
  final forca = _forca0 + n;
  final centro = (_forca0 * _media0 + n * media) / forca;
  final a = _a0 + n / 2;
  final b =
      _b0 +
      desvios / 2 +
      _forca0 * n * (media - _media0) * (media - _media0) / (2 * forca);
  // t de Student com 2a graus de liberdade.
  final escala2 = b / a * (1 + 1 / forca);
  double densidade(double v) => math
      .pow(1 + (v - centro) * (v - centro) / (2 * a * escala2), -(a + .5))
      .toDouble();
  return _normalizar({
    for (var l = cicloMinimo; l <= cicloMaximo; l++)
      l: [-.4, -.2, 0.0, .2, .4].fold(0.0, (s, d) => s + densidade(l + d)),
  });
}

/// A menor sequência de dias que soma pelo menos a chance pedida.
class Faixa {
  const Faixa(this.inicio, this.fim, this.chance);
  final int inicio, fim;
  final double chance;

  bool contem(int v) => v >= inicio && v <= fim;

  static Faixa de(Distribuicao d, [double minimo = .8]) {
    final dias = d.keys.toList()..sort();
    Faixa? melhor;
    for (var i = 0; i < dias.length; i++) {
      var soma = 0.0;
      for (var j = i; j < dias.length; j++) {
        soma += d[dias[j]]!;
        if (soma < minimo - 1e-9) continue;
        final f = Faixa(dias[i], dias[j], soma);
        final menor = melhor == null
            ? -1
            : (f.fim - f.inicio) - (melhor.fim - melhor.inicio);
        if (menor < 0 || menor == 0 && f.chance > melhor!.chance) melhor = f;
        break;
      }
    }
    return melhor!;
  }
}

int maisProvavel(Distribuicao d) =>
    d.entries.reduce((a, b) => b.value > a.value ? b : a).key;

/// Probabilidade de a ovulação cair em cada dia, contado do início do ciclo
/// (0 = primeiro dia). A fase lútea começa no dia seguinte à ovulação.
Distribuicao _ovulacao(Distribuicao duracoes) {
  final d = <int, double>{};
  for (final MapEntry(key: l, value: p) in duracoes.entries) {
    final lutea = _normalizar({
      for (var k = 5; k <= 19 && l - k - 1 >= 4; k++)
        k: math.exp(-math.pow((k - _lutea(l)) / _desvioLutea, 2) / 2),
    });
    for (final MapEntry(key: k, value: q) in lutea.entries) {
      d.update(l - k - 1, (v) => v + p * q, ifAbsent: () => p * q);
    }
  }
  return d;
}

/// O que o oráculo diz hoje. Os dias das distribuições são contados a partir
/// de [inicio], o primeiro dia da última menstruação.
class Previsao {
  Previsao._(this.inicio, this.hoje, this.ciclosUsados, this.proxima)
    : ovulacao = _ovulacao(proxima);

  final DateTime inicio, hoje;
  final int ciclosUsados;
  final Distribuicao proxima, ovulacao;

  /// Dia do ciclo, começando em 1.
  int get diaDoCiclo => diasEntre(inicio, hoje) + 1;

  late final faixaProxima = Faixa.de(proxima);
  late final faixaOvulacao = Faixa.de(ovulacao);

  DateTime data(int dias) => mais(inicio, dias);

  /// Nulo sem nenhuma menstruação registrada, ou quando a última já é antiga
  /// demais para o ciclo ainda ser o mesmo.
  static Previsao? calcular(List<Periodo> m, DateTime hoje) {
    if (m.isEmpty) return null;
    final passados = diasEntre(m.last.inicio, hoje);
    if (passados > cicloMaximo || passados < 0) return null;
    final duracoes = [
      for (final c in ciclosCompletos(m))
        if (c.valido) c.duracao,
    ];
    // A próxima ainda não veio, então só valem as durações que faltam cumprir.
    final proxima = _normalizar({
      for (final e in duracaoDoProximo(duracoes).entries)
        if (e.key >= passados) e.key: e.value,
    });
    return Previsao._(
      m.last.inicio,
      hoje,
      math.min(duracoes.length, _maximoDeCiclos),
      proxima,
    );
  }
}

/// Um ciclo que já terminou, com a previsão que o modelo faria no começo dele,
/// usando só os ciclos anteriores.
class Conferencia {
  Conferencia(this.ciclo, this.previsto, this.faixa);
  final Ciclo ciclo;
  final int previsto;
  final Faixa faixa;

  /// Dias de diferença: positivo quando veio depois do previsto.
  int get erro => ciclo.duracao - previsto;
  bool get acertou => faixa.contem(ciclo.duracao);
}

List<Conferencia> conferir(List<Ciclo> ciclos) {
  final anteriores = <int>[];
  final lista = <Conferencia>[];
  for (final c in ciclos.where((c) => c.valido)) {
    final d = duracaoDoProximo(anteriores);
    lista.add(Conferencia(c, maisProvavel(d), Faixa.de(d)));
    anteriores.add(c.duracao);
  }
  return lista;
}
