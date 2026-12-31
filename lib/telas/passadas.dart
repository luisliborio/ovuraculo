import 'package:material_ui/material_ui.dart';

import '../dados/ciclos.dart';
import '../dados/diario.dart';
import '../tema.dart';
import 'datas.dart';

/// Menstruações registradas, com a opção de informar as antigas só pelo início
/// e pelo fim.
class TelaPassadas extends StatelessWidget {
  const TelaPassadas({super.key, required this.diario, this.hoje});
  final Diario diario;

  /// Só para testes.
  final DateTime? hoje;

  Future<void> _informar(BuildContext context, [Periodo? trocar]) async {
    final hoje = DateUtils.dateOnly(this.hoje ?? DateTime.now());
    final faixa = await showDateRangePicker(
      context: context,
      firstDate: DateTime(hoje.year - 10),
      lastDate: hoje,
      currentDate: hoje,
      initialDateRange: trocar == null
          ? null
          : DateTimeRange(
              start: DateUtils.dateOnly(_local(trocar.inicio)),
              end: DateUtils.dateOnly(_local(trocar.fim)),
            ),
      helpText: 'Primeiro e último dia da menstruação',
      saveText: 'Salvar',
    );
    if (faixa == null || !context.mounted) return;
    final total = diasEntre(diaDe(faixa.start), diaDe(faixa.end)) + 1;
    if (total > 12 && !await _confirmar(context, total)) return;
    if (trocar != null) await diario.apagarMenstruacao(trocar);
    await diario.informarMenstruacao(faixa.start, faixa.end);
  }

  static DateTime _local(DateTime d) => DateTime(d.year, d.month, d.day);

  Future<bool> _confirmar(BuildContext context, int total) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Foram mesmo $total dias?'),
          content: const Text(
            'Escolha o primeiro e o último dia de uma só menstruação. Para '
            'informar outra, adicione de novo.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Corrigir'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sim, salvar'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _apagar(BuildContext context, Periodo p) async {
    final mensagens = ScaffoldMessenger.of(context);
    await diario.apagarMenstruacao(p);
    mensagens
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Menstruação apagada'),
          persist: false,
          action: SnackBarAction(
            label: 'Desfazer',
            onPressed: () => diario.informarMenstruacao(p.inicio, p.fim),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Menstruações passadas')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _informar(context),
        icon: const Icon(Icons.add),
        label: const Text('Adicionar'),
      ),
      body: ListenableBuilder(
        listenable: diario,
        builder: (context, _) {
          final lista = menstruacoes(diario.dias.values);
          final cor = corMenstruacao(Theme.of(context).brightness);
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: larguraConteudo),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 96),
                children: [
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text(
                      'Informe o primeiro e o último dia de cada menstruação '
                      'que você lembra. Duas ou três já ajudam a previsão. As '
                      'dores desses dias ficam como não registradas, e não '
                      'como zero.',
                    ),
                  ),
                  if (lista.isEmpty)
                    const ListTile(
                      title: Text('Nenhuma menstruação registrada ainda.'),
                    ),
                  for (var i = lista.length - 1; i >= 0; i--)
                    _linha(
                      context,
                      cor,
                      lista[i],
                      i + 1 < lista.length
                          ? diasEntre(lista[i].inicio, lista[i + 1].inicio)
                          : null,
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _linha(BuildContext context, Color cor, Periodo p, int? ciclo) {
    final editavel = diario.podeApagar(p);
    return ListTile(
      leading: Icon(Icons.water_drop, color: cor),
      title: Text('${intervalo(p.inicio, p.fim)} de ${p.fim.year}'),
      subtitle: Text(
        [
          dias(p.dias),
          if (ciclo != null) 'ciclo de ${dias(ciclo)}',
          if (!editavel) 'do registro diário',
        ].join(' · '),
      ),
      onTap: editavel ? () => _informar(context, p) : null,
      trailing: editavel
          ? IconButton(
              tooltip: 'Apagar',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _apagar(context, p),
            )
          : null,
    );
  }
}
