import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ovuraculo/dados/ciclos.dart';
import 'package:ovuraculo/dados/registro.dart';
import 'package:ovuraculo/telas/previsoes.dart';
import 'package:ovuraculo/tema.dart';

final hoje = DateTime.utc(2026, 12, 31);

List<Registro> historico(List<int> duracoes, {int desde = 12}) {
  final r = Random(3), lista = <Registro>[];
  var inicio = mais(hoje, -desde - duracoes.fold(0, (a, b) => a + b));
  for (final l in [...duracoes, desde + 1]) {
    for (var k = 0; k < l; k++) {
      lista.add(
        Registro(
          data: chaveDoDia(mais(inicio, k)),
          valores: {
            'normal': true,
            if (k < 5) 'menstruacao': true,
            if (k < 5) 'dor_menstruacao': r.nextInt(5),
            if (k == 14) 'dor_ovulacao': true,
          },
        ),
      );
    }
    inicio = mais(inicio, l);
  }
  return lista;
}

void main() {
  for (final largura in [320.0, 390.0, 1100.0]) {
    for (final (nome, registros) in [
      ('sem nada', <Registro>[]),
      ('primeira menstruação', historico([])),
      ('seis ciclos', historico([28, 31, 27, 56, 29, 24])),
      ('muito atrasada', historico([28], desde: 70)),
    ]) {
      testWidgets('$nome, ${largura.toInt()} de largura', (t) async {
        t.view.physicalSize = Size(largura, 1600);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          MaterialApp(
            theme: tema(Brightness.light),
            home: Scaffold(
              body: Previsoes(registros: registros, hoje: hoje),
            ),
          ),
        );
        for (final aba in ['Previsão', 'Ciclos', 'Sintomas', 'Dados']) {
          await t.tap(find.text(aba));
          await t.pumpAndSettle();
          expect(t.takeException(), isNull, reason: aba);
        }
      });
    }
  }
}
