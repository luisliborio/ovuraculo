import 'package:ovuraculo/dados/diario.dart';
import 'package:ovuraculo/dados/remoto.dart';
import 'package:sembast/sembast_memory.dart';

/// Banco online falso, com a mesma regra do banco de verdade: uma edição mais
/// antiga que a guardada é ignorada, e a hora de recebimento sempre cresce.
class RemotoFalso implements Remoto {
  final linhas = <String, Map<String, Object?>>{};
  bool offline = false;
  int _recebidos = 0;

  @override
  Future<void> enviar(List<Map<String, Object?>> novas) async {
    if (offline) throw Exception('sem rede');
    for (final l in novas) {
      final atual = linhas[l['data']];
      if (atual != null && _hora(l).isBefore(_hora(atual))) continue;
      linhas[l['data'] as String] = {
        ...l,
        'recebido_em': (++_recebidos).toString().padLeft(9, '0'),
      };
    }
  }

  DateTime _hora(Map<String, Object?> l) =>
      DateTime.parse(l['atualizado_em'] as String);

  @override
  Future<List<Map<String, dynamic>>> buscarDesde(String? desde) async {
    if (offline) throw Exception('sem rede');
    return [
      for (final l in linhas.values)
        if (desde == null || (l['recebido_em'] as String).compareTo(desde) > 0)
          Map<String, dynamic>.of(l),
    ]..sort(
      (a, b) =>
          (a['recebido_em'] as String).compareTo(b['recebido_em'] as String),
    );
  }
}

Future<Diario> novoDiario(Remoto? remoto) async {
  final db = await newDatabaseFactoryMemory().openDatabase('t');
  final d = Diario(db, remoto, espera: const Duration(days: 1));
  await d.carregar();
  return d;
}
