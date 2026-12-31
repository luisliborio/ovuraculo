import 'package:flutter_test/flutter_test.dart';
import 'package:ovuraculo/dados/exportacao.dart';
import 'package:ovuraculo/dados/registro.dart';

void main() {
  final registros = [
    Registro(
      data: '2026-12-02',
      valores: {
        'normal': true,
        'menstruacao': true,
        'fluxo': 'medio',
        'dor_menstruacao': 2,
        'obs': 'veio; "forte"',
      },
    ),
    Registro(data: '2026-12-03'),
    Registro(
      data: '2026-11-04',
      valores: {'menstruacao': true},
      origem: 'passado',
    ),
  ];

  test('CSV em ordem, só dias registrados, e vazio no que não se sabe', () {
    final l = exportarCsv(registros).split('\r\n');
    expect(l, hasLength(3));
    expect(l[0], startsWith('Data;Tudo normal;Menstruação;Fluxo;'));
    expect(l[1], '04/11/2026;;1${';' * 16}');
    expect(l[2], startsWith('02/12/2026;0;1;médio;2;0;;0;;;0;0;0;0;normal;'));
    expect(l[2], endsWith(';"veio; ""forte"""'));
  });

  test('sem observações a coluna some', () {
    final csv = exportarCsv(registros, comObs: false);
    expect(csv, isNot(contains('Observação')));
    expect(csv, isNot(contains('forte')));
  });
}
