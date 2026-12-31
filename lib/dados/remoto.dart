import 'package:supabase_flutter/supabase_flutter.dart';

/// O banco online. Separado em uma interface para os testes usarem um falso.
abstract class Remoto {
  Future<void> enviar(List<Map<String, Object?>> linhas);

  /// Registros que o banco recebeu depois de [desde] (todos, se nulo), do mais
  /// antigo ao mais novo. [desde] é o `recebido_em` da última linha já buscada.
  Future<List<Map<String, dynamic>>> buscarDesde(String? desde);
}

/// Explica um erro que veio do banco; nulo se foi falta de conexão.
String? motivoDaRecusa(Object e) => e is! PostgrestException
    ? null
    : switch (e.code) {
        'PGRST205' ||
        '42P01' => 'as tabelas não foram criadas (rode o SQL no Supabase)',
        '42501' => 'sem permissão para gravar',
        _ => 'erro ${e.code ?? 'desconhecido'}',
      };

class RemotoSupabase implements Remoto {
  RemotoSupabase(this._cliente);
  final SupabaseClient _cliente;

  /// O Supabase devolve no máximo 1000 linhas por busca.
  static const _pagina = 1000;

  @override
  Future<void> enviar(List<Map<String, Object?>> linhas) async {
    if (linhas.isEmpty) return;
    await _cliente.from('registros').upsert(linhas, onConflict: 'user_id,data');
  }

  @override
  Future<List<Map<String, dynamic>>> buscarDesde(String? desde) async {
    final tudo = <Map<String, dynamic>>[];
    while (true) {
      var q = _cliente.from('registros').select();
      if (desde != null) q = q.gt('recebido_em', desde);
      final parte = await q
          .order('recebido_em', ascending: true)
          .limit(_pagina);
      tudo.addAll(parte);
      if (parte.length < _pagina) return tudo;
      desde = parte.last['recebido_em'] as String;
    }
  }
}
