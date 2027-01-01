import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ovuraculo/dados/lembretes.dart';
import 'package:ovuraculo/telas/lembrete.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AparelhoFalso implements Aparelho {
  @override
  Situacao situacao = Situacao.pronto;
  @override
  String fuso = 'America/Sao_Paulo';
  @override
  String? hora;
  Inscricao? inscricao;
  bool recusa = false;
  int n = 0;

  @override
  Future<Inscricao?> atual() async => inscricao;
  @override
  Future<Inscricao> ligar(String chave) async {
    if (recusa) {
      situacao = Situacao.bloqueado;
      throw Exception('NotAllowedError');
    }
    return inscricao = Inscricao('https://web.push.apple.com/${++n}', 'p', 'a');
  }

  @override
  Future<void> desligar() async => inscricao = null;
}

class BancoFalso implements BancoLembretes {
  final linhas = <String, Lembrete>{};
  Object? falha;
  bool enviarNoTeste = true;

  @override
  Future<String> chave() async => falha == null ? 'k' : throw falha!;
  @override
  Future<Lembrete?> ler(String e) async => linhas[e];
  @override
  Future<void> salvar(Inscricao i, String hora, String fuso) async =>
      linhas[i.endpoint] = Lembrete(hora: hora, fuso: fuso);
  @override
  Future<void> pedirTeste(String e) async => linhas[e] = Lembrete(
    hora: linhas[e]!.hora,
    fuso: linhas[e]!.fuso,
    teste: !enviarNoTeste,
    enviadoEm: enviarNoTeste ? DateTime(2030) : null,
  );
  @override
  Future<void> apagar(String e) async => linhas.remove(e);
}

void main() {
  late AparelhoFalso a;
  late BancoFalso b;
  late Lembretes l;
  setUp(() => l = Lembretes(a = AparelhoFalso(), b = BancoFalso()));

  Future<void> abrir(WidgetTester t) async {
    await t.pumpWidget(
      MaterialApp(
        home: TelaLembrete(lembretes: l, intervalo: const Duration(seconds: 1)),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('liga, testa e desliga', (t) async {
    await abrir(t);
    await t.tap(find.text('Ligar lembrete'));
    await t.pumpAndSettle();
    expect(find.text('Ligado neste aparelho, às 21:00.'), findsOneWidget);
    expect(b.linhas.values.single.hora, '21:00');
    expect(a.hora, '21:00');

    await t.tap(find.text('Enviar um teste'));
    await t.pump();
    await t.pump();
    expect(find.textContaining('até 1 minuto'), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(find.textContaining('Teste enviado'), findsOneWidget);

    await t.tap(find.text('Desligar lembrete'));
    await t.pumpAndSettle();
    expect(find.text('Ligar lembrete'), findsOneWidget);
    expect(b.linhas, isEmpty);
    expect(a.hora, isNull);
  });

  testWidgets('teste que nunca sai termina com a explicação', (t) async {
    b.enviarNoTeste = false;
    await l.ligar('k', '20:30');
    await abrir(t);
    await t.tap(find.text('Enviar um teste'));
    for (var i = 0; i < 26; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(find.textContaining('ainda não saiu'), findsOneWidget);
  });

  testWidgets('explica o que falta em cada caso', (t) async {
    a.situacao = Situacao.instalar;
    await abrir(t);
    expect(find.textContaining('Tela de Início'), findsOneWidget);

    await t.pumpWidget(const SizedBox());
    a.situacao = Situacao.pronto;
    b.falha = FunctionException(status: 401);
    await abrir(t);
    expect(find.textContaining('JWT'), findsOneWidget);

    b.falha = null;
    await t.tap(find.text('Tentar de novo'));
    await t.pumpAndSettle();
    a.recusa = true;
    await t.tap(find.text('Ligar lembrete'));
    await t.pumpAndSettle();
    expect(find.textContaining('bloqueadas'), findsOneWidget);
  });

  test('ao abrir o app, refaz a inscrição perdida e corrige o fuso', () async {
    await l.renovar();
    expect(b.linhas, isEmpty); // nunca foi ligado

    await l.ligar('k', '20:30');
    b.linhas.clear(); // o serviço cancelou e a função apagou a linha
    await l.renovar();
    expect(b.linhas.keys.single, endsWith('/2'));
    expect(b.linhas.values.single.hora, '20:30');

    a.fuso = 'America/Manaus';
    await l.renovar();
    expect(b.linhas.values.single.fuso, 'America/Manaus');
  });
}
