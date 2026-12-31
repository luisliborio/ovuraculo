import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ovuraculo/dados/ciclos.dart';
import 'package:ovuraculo/dados/previsao.dart';
import 'package:ovuraculo/dados/registro.dart';

Registro sangrou(DateTime d, [String? fluxo]) => Registro(
  data: chaveDoDia(d),
  valores: {'menstruacao': true, 'fluxo': fluxo},
);

/// Menstruações de 5 dias começando em cada data.
List<Registro> comInicios(List<DateTime> inicios) => [
  for (final i in inicios)
    for (var k = 0; k < 5; k++) sangrou(mais(i, k)),
];

final d0 = DateTime.utc(2026, 1, 5);

void main() {
  group('menstruações', () {
    test('escape não abre ciclo, e uma falha de até 2 dias não separa', () {
      final m = menstruacoes([
        sangrou(mais(d0, -1), 'escape'),
        sangrou(d0, 'leve'),
        sangrou(mais(d0, 3), 'forte'),
        sangrou(mais(d0, 4), 'escape'),
      ]);
      expect(m, hasLength(1));
      expect(m.first.inicio, d0);
      expect(m.first.dias, 4);
    });

    test('sangramento no meio do ciclo não abre outro', () {
      final m = menstruacoes([
        ...comInicios([d0, mais(d0, 28)]),
        sangrou(mais(d0, 13), 'leve'),
      ]);
      expect([for (final c in ciclosCompletos(m)) c.duracao], [28]);
    });

    test('ordem dos registros não importa, e o horário de verão não erra', () {
      final r = comInicios([
        DateTime.utc(2026, 10, 5),
        DateTime.utc(2026, 11, 2),
      ]).reversed;
      expect(ciclosCompletos(menstruacoes(r)).single.duracao, 28);
    });
  });

  group('previsão', () {
    test('sem menstruação, ou com a última antiga demais, não prevê', () {
      expect(Previsao.calcular([], d0), isNull);
      final m = menstruacoes(comInicios([d0]));
      expect(Previsao.calcular(m, mais(d0, 51)), isNull);
      expect(Previsao.calcular(m, mais(d0, 50)), isNotNull);
    });

    test('ciclos regulares estreitam a faixa em torno deles', () {
      Previsao com(int n) => Previsao.calcular(
        menstruacoes(
          comInicios([for (var i = 0; i <= n; i++) mais(d0, 26 * i)]),
        ),
        mais(d0, 26 * n),
      )!;
      int largura(Previsao p) => p.faixaProxima.fim - p.faixaProxima.inicio;
      expect(largura(com(0)), greaterThan(largura(com(3))));
      expect(largura(com(3)), greaterThan(largura(com(10))));
      expect(maisProvavel(com(10).proxima), 26);
      // Cerca de 13 dias antes da próxima menstruação.
      expect(maisProvavel(com(10).ovulacao), inInclusiveRange(11, 14));
    });

    test('se atrasa, a previsão anda para a frente e segue somando 1', () {
      final m = menstruacoes(
        comInicios([for (var i = 0; i <= 5; i++) mais(d0, 28 * i)]),
      );
      final p = Previsao.calcular(m, mais(m.last.inicio, 33))!;
      expect(p.diaDoCiclo, 34);
      expect(p.proxima.keys.reduce(min), 33);
      expect(p.proxima.values.reduce((a, b) => a + b), closeTo(1, 1e-9));
      expect(p.ovulacao.values.reduce((a, b) => a + b), closeTo(1, 1e-9));
    });

    test('uma menstruação antiga incluída depois muda a previsão', () {
      final agora = comInicios([mais(d0, 60)]);
      final depois = [
        ...agora,
        ...comInicios([d0, mais(d0, 30)]),
      ];
      final hoje = mais(d0, 62);
      expect(Previsao.calcular(menstruacoes(agora), hoje)!.ciclosUsados, 0);
      expect(Previsao.calcular(menstruacoes(depois), hoje)!.ciclosUsados, 2);
    });

    test('ciclo longo demais fica fora das contas', () {
      final c = ciclosCompletos(
        menstruacoes(comInicios([d0, mais(d0, 28), mais(d0, 84)])),
      );
      expect([for (final x in c) x.valido], [true, false]);
      expect(conferir(c), hasLength(1));
    });
  });

  // Mulheres simuladas com a variação do estudo: a faixa que promete 80% ou
  // mais precisa acertar isso, com poucos e com muitos ciclos.
  test('as faixas acertam o quanto prometem', () {
    final r = Random(7);
    double normal() =>
        sqrt(-2 * log(1 - r.nextDouble())) * cos(2 * pi * r.nextDouble());
    final acertos = <int, int>{}, largura = <int, int>{};
    var ovulacoes = 0, prometido = 0.0;
    const mulheres = 3000;
    for (var i = 0; i < mulheres; i++) {
      final media = 29.3 + 3.7 * normal();
      // Desvio por mulher: 2,6 em média, com bastante diferença entre elas.
      final desvio = sqrt(
        6.5 / (-log(1 - r.nextDouble()) - log(1 - r.nextDouble())) * 2,
      );
      int ciclo() => (media + desvio * normal()).round().clamp(15, 50);
      final x = <int>[];
      for (var n = 0; n <= 10; n++) {
        final real = ciclo();
        if (n == 0 || n == 3 || n == 10) {
          final d = duracaoDoProximo(x);
          final f = Faixa.de(d);
          if (f.contem(real)) {
            acertos.update(n, (v) => v + 1, ifAbsent: () => 1);
          }
          largura.update(
            n,
            (v) => v + f.fim - f.inicio + 1,
            ifAbsent: () => f.fim - f.inicio + 1,
          );
          if (n == 3) {
            final inicios = [d0];
            for (final v in x) {
              inicios.add(mais(inicios.last, v));
            }
            final p = Previsao.calcular(
              menstruacoes(comInicios(inicios)),
              inicios.last,
            )!;
            // Fase lútea do estudo, menor nos ciclos curtos.
            final m = real <= 20
                ? 8.0
                : real <= 24
                ? 11.0
                : real <= 30
                ? 12.4
                : 12.9;
            final lutea = (m + 2.4 * normal()).round();
            if (p.faixaOvulacao.contem(real - lutea - 1)) ovulacoes++;
            prometido += p.faixaOvulacao.chance;
          }
        }
        x.add(real);
      }
    }
    for (final n in [0, 3, 10]) {
      final taxa = acertos[n]! / mulheres;
      printOnFailure('$n ciclos: $taxa, ${largura[n]! / mulheres} dias');
      // ignore: avoid_print
      print('$n ciclos: acerto $taxa, faixa de ${largura[n]! / mulheres} dias');
      expect(taxa, inInclusiveRange(.77, .92));
    }
    // ignore: avoid_print
    print(
      'ovulação: acerto ${ovulacoes / mulheres}, prometido ${prometido / mulheres}',
    );
    expect(ovulacoes / mulheres, inInclusiveRange(.77, .92));
  });
}
