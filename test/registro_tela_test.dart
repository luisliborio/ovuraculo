import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ovuraculo/dados/diario.dart';
import 'package:ovuraculo/telas/registro.dart';
import 'package:ovuraculo/tema.dart';

import 'remoto_falso.dart';

void main() {
  late Diario d;
  var agora = DateTime(2026, 12, 31, 10);
  const hoje = '2026-12-31', ontem = '2026-12-30';

  Future<void> abrir(WidgetTester t, {double largura = 390}) async {
    agora = DateTime(2026, 12, 31, 10);
    await t.runAsync(() async => d = await novoDiario(null));
    t.view.physicalSize = Size(largura, 1800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: tema(Brightness.light),
        home: Scaffold(
          body: TelaRegistro(diario: d, hoje: () => agora),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tocar(WidgetTester t, String texto) async {
    await t.tap(find.text(texto).last);
    await t.pumpAndSettle();
  }

  testWidgets('abrir registra hoje; ontem espera um toque', (t) async {
    await abrir(t);
    expect(d.dia(hoje).tudoNormal, isTrue);
    expect(find.textContaining('· registrado'), findsOneWidget);
    await t.tap(find.byTooltip('Dia anterior'));
    await t.pumpAndSettle();
    expect(find.text('Ontem'), findsOneWidget);
    expect(d.dia(ontem).registrado, isFalse);
    await tocar(t, 'Tudo normal neste dia');
    expect(d.dia(ontem).tudoNormal, isTrue);
  });

  testWidgets('menstruação abre fluxo e dor, e religar traz de volta', (
    t,
  ) async {
    await abrir(t);
    expect(find.text('Fluxo'), findsNothing);
    await tocar(t, 'Menstruação');
    await tocar(t, 'Escape');
    expect(find.textContaining('Escape não conta'), findsOneWidget);
    final barra = t.getRect(
      find.byKey(const ValueKey('barra-dor_menstruacao')),
    );
    await t.tapAt(Offset(barra.left + barra.width * .7, barra.center.dy));
    await t.pumpAndSettle();
    expect(d.dia(hoje)['dor_menstruacao'], 3);
    expect(find.text('Desmarcado porque há anotações'), findsOneWidget);

    await tocar(t, 'Menstruação');
    expect(d.dia(hoje)['fluxo'], isNull);
    expect(d.dia(hoje).tudoNormal, isTrue);
    await tocar(t, 'Menstruação');
    expect(d.dia(hoje)['fluxo'], 'escape');
    expect(d.dia(hoje)['dor_menstruacao'], 3);
  });

  testWidgets('marcar tudo normal apaga as anotações e dá para desfazer', (
    t,
  ) async {
    await abrir(t);
    await tocar(t, 'Inchaço');
    await tocar(t, 'Preso');
    await tocar(t, 'Ponstan');
    expect(d.dia(hoje)['ponstan'], isTrue);
    await tocar(t, 'Tudo normal hoje');
    expect(d.dia(hoje).temAnotacao, isFalse);
    await tocar(t, 'Desfazer');
    expect(d.dia(hoje)['inchaco'], isTrue);
    expect(d.dia(hoje)['intestino'], 'preso');
  });

  testWidgets('observação vai para o dia certo ao trocar de dia', (t) async {
    await abrir(t);
    await t.enterText(find.byType(TextField), 'cólica cedo');
    await t.tap(find.byTooltip('Dia anterior'));
    await t.pumpAndSettle(const Duration(seconds: 1));
    expect(d.dia(hoje)['obs'], 'cólica cedo');
    expect(d.dia(ontem)['obs'], '');
  });

  testWidgets('voltar ao app no dia seguinte abre e registra o novo dia', (
    t,
  ) async {
    await abrir(t);
    agora = DateTime(2027, 1, 1, 8);
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await t.pumpAndSettle();
    expect(find.text('Hoje'), findsOneWidget);
    expect(d.dia('2027-01-01').tudoNormal, isTrue);
  });

  for (final l in [320.0, 1100.0]) {
    testWidgets('cabe em ${l.toInt()} de largura', (t) async {
      await abrir(t, largura: l);
      await tocar(t, 'Menstruação');
      expect(t.takeException(), isNull);
    });
  }
}
