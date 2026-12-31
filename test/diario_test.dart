import 'package:flutter_test/flutter_test.dart';
import 'package:ovuraculo/dados/diario.dart';
import 'package:ovuraculo/dados/registro.dart';

import 'remoto_falso.dart';

void main() {
  final hoje = DateTime.now();
  final chave = chaveDoDia(hoje);
  late RemotoFalso remoto;
  late Diario d;

  setUp(() async {
    remoto = RemotoFalso();
    d = await novoDiario(remoto);
  });
  tearDown(() => d.dispose());

  test('dia nunca aberto não está registrado', () {
    expect(d.dia(chave).registrado, isFalse);
    expect(d.dia(chave).tudoNormal, isFalse);
  });

  test('abrir o dia registra como normal, e anotar desmarca', () async {
    await d.abrirDia(hoje);
    expect(d.dia(chave).tudoNormal, isTrue);
    await d.alterar(chave, {'inchaco': true});
    expect(d.dia(chave).tudoNormal, isFalse);
    expect(d.dia(chave).registrado, isTrue);
    await d.alterar(chave, {'inchaco': false});
    expect(d.dia(chave).tudoNormal, isTrue);
  });

  test('abrir de novo não refaz um dia desmarcado de propósito', () async {
    await d.abrirDia(hoje);
    await d.alterar(chave, {'normal': false});
    await d.abrirDia(hoje);
    expect(d.dia(chave).registrado, isFalse);
  });

  test('dor zero, intestino e texto são anotações; espaço não', () {
    final r = Registro(data: chave);
    expect(r.com({'dor_pelvica': 0}).temAnotacao, isTrue);
    expect(r.com({'intestino': 'preso'}).temAnotacao, isTrue);
    expect(r.com({'obs': 'x'}).temAnotacao, isTrue);
    expect(r.com({'obs': '  '}).temAnotacao, isFalse);
  });

  test('abrir em outro aparelho não apaga o que já foi anotado', () async {
    await d.abrirDia(hoje);
    await d.alterar(chave, {'menstruacao': true, 'fluxo': 'leve'});
    await d.sincronizar();

    final outro = await novoDiario(remoto);
    await outro.abrirDia(hoje);
    await outro.sincronizar();
    expect(outro.dia(chave)['fluxo'], 'leve');
    expect(remoto.linhas[chave]!['fluxo'], 'leve');
    outro.dispose();
  });

  test('sem rede fica pendente, e depois envia', () async {
    remoto.offline = true;
    await d.alterar(chave, {'dor_sexo': 3, 'sexo': true});
    await d.sincronizar();
    expect(d.estado, EstadoSync.semConexao);
    expect(d.pendentes, 1);
    remoto.offline = false;
    await d.sincronizar();
    expect(d.pendentes, 0);
    expect(d.estado, EstadoSync.sincronizado);
    expect(remoto.linhas[chave]!['dor_sexo'], 3);
  });

  test('edição antiga que chega atrasada é vista pelos outros', () async {
    final outro = await novoDiario(remoto);
    // Este aparelho anota sem rede; o outro anota depois e sincroniza antes.
    remoto.offline = true;
    await d.alterar('2026-01-01', {'estresse': true});
    remoto.offline = false;
    await outro.alterar('2026-01-02', {'estresse': true});
    await outro.sincronizar();
    await d.sincronizar();
    await outro.sincronizar();
    expect(outro.dia('2026-01-01')['estresse'], isTrue);
    outro.dispose();
  });

  test(
    'em conflito vale a edição mais recente, não a que chega por último',
    () async {
      final outro = await novoDiario(remoto);
      await d.alterar(chave, {'dor_pelvica': 1});
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await outro.alterar(chave, {'dor_pelvica': 4});
      await outro.sincronizar();
      await d.sincronizar();
      expect(d.dia(chave)['dor_pelvica'], 4);
      expect(remoto.linhas[chave]!['dor_pelvica'], 4);
      outro.dispose();
    },
  );

  test('vai ao banco e volta igual; guarda no aparelho com a pendência', () {
    final r = Registro(data: chave).com({
      'menstruacao': true,
      'fluxo': 'medio',
      'dor_menstruacao': 2,
      'obs': 'teste',
    });
    expect(Registro.doBanco(Map.of(r.paraBanco())).valores, r.valores);
    expect(Registro.doLocal(r.paraLocal()).pendente, isTrue);
    expect(r.maiorDor, 2);
  });
}
