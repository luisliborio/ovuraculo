import '../campos.dart';
import 'registro.dart';

/// Monta um CSV com todos os dias registrados. Usa ponto e vírgula porque é o
/// separador que o Excel em português espera. Num dia de menstruação passada só
/// ela é conhecida, e o resto fica vazio.
String exportarCsv(Iterable<Registro> registros, {bool comObs = true}) {
  final colunas = [
    for (final c in campos)
      if (comObs || c.id != 'obs') c,
  ];
  final linhas = <List<String>>[
    ['Data', for (final c in colunas) c.rotulo],
  ];
  final dias = registros.where((r) => r.registrado).toList()
    ..sort((a, b) => a.data.compareTo(b.data));
  for (final r in dias) {
    linhas.add([
      _data(r.data),
      for (final c in colunas) textoDoCampo(c, r, sim: '1', nao: '0'),
    ]);
  }
  return linhas.map((l) => l.map(_celula).join(';')).join('\r\n');
}

String _data(String chave) {
  final p = chave.split('-');
  return '${p[2]}/${p[1]}/${p[0]}';
}

/// O valor de um campo em texto; vazio quando não se sabe.
String textoDoCampo(
  Campo c,
  Registro r, {
  String sim = 'sim',
  String nao = '',
}) {
  if (r.passado && c.id != menstruacao.id) return '';
  final v = r[c.id];
  return switch (c.tipo) {
    TipoCampo.marcador =>
      (c.id == campoNormal ? r.tudoNormal : v == true) ? sim : nao,
    TipoCampo.escolha =>
      (c.id == 'fluxo' ? fluxos : intestinos)[v]?.toLowerCase() ?? '',
    _ => v?.toString() ?? '',
  };
}

String _celula(String s) =>
    RegExp(r'[";\r\n]').hasMatch(s) ? '"${s.replaceAll('"', '""')}"' : s;

/// Nome do arquivo com a data de hoje, ex.: ovuraculo-2026-12-31.csv
String nomeDoArquivo(DateTime hoje) => 'ovuraculo-${chaveDoDia(hoje)}.csv';
