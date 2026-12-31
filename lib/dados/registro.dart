import '../campos.dart';

/// Data no formato do banco (aaaa-mm-dd), sempre no fuso do aparelho.
String chaveDoDia(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Um dia do diário. Os valores ficam num mapa indexado pelo id do campo.
class Registro {
  Registro({
    required this.data,
    Map<String, Object?>? valores,
    DateTime? atualizadoEm,
    this.origem = 'app',
    this.pendente = false,
  }) : valores = {for (final c in campos) c.id: c.padrao, ...?valores},
       atualizadoEm =
           atualizadoEm ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

  /// aaaa-mm-dd
  final String data;
  final Map<String, Object?> valores;
  final DateTime atualizadoEm;
  final String origem;

  /// Alterado no aparelho e ainda não enviado ao banco.
  final bool pendente;

  /// Algo foi anotado, além da confirmação de "tudo normal".
  bool get temAnotacao => campos.any((c) {
    if (c.id == campoNormal) return false;
    final v = valores[c.id];
    return v is String && c.tipo == TipoCampo.texto
        ? v.trim().isNotEmpty
        : v != c.padrao;
  });

  /// Dia de uma menstruação antiga, informada só por início e fim: dele não se
  /// sabe mais nada.
  bool get passado => origem == 'passado';

  bool get tudoNormal => valores[campoNormal] == true && !temAnotacao;
  bool get registrado => valores[campoNormal] == true || temAnotacao;

  /// A maior dor informada no dia; nula se nenhuma foi.
  int? get maiorDor {
    int? maior;
    for (final c in campos.where((c) => c.tipo == TipoCampo.dor)) {
      final v = valores[c.id] as int?;
      if (v != null && (maior == null || v > maior)) maior = v;
    }
    return maior;
  }

  Object? operator [](String campo) => valores[campo];

  /// O dia com valores novos. Sem dizer a [origem], passa a ser um dia anotado
  /// no registro diário.
  Registro com(
    Map<String, Object?> novos, {
    DateTime? agora,
    String origem = 'app',
  }) => Registro(
    data: data,
    valores: {...valores, ...novos},
    atualizadoEm: (agora ?? DateTime.now()).toUtc(),
    origem: origem,
    pendente: true,
  );

  Registro enviado() => Registro(
    data: data,
    valores: valores,
    atualizadoEm: atualizadoEm,
    origem: origem,
  );

  /// Formato das colunas da tabela `registros`.
  Map<String, Object?> paraBanco() => {
    'data': data,
    ...valores,
    'origem': origem,
    'atualizado_em': atualizadoEm.toUtc().toIso8601String(),
  };

  factory Registro.doBanco(Map<String, dynamic> m) => Registro(
    data: m['data'] as String,
    valores: {
      for (final c in campos)
        if (m.containsKey(c.id))
          c.id: c.tipo == TipoCampo.dor
              ? (m[c.id] as num?)?.toInt()
              : m[c.id] ?? c.padrao,
    },
    atualizadoEm: DateTime.parse(m['atualizado_em'] as String).toUtc(),
    origem: (m['origem'] as String?) ?? 'app',
  );

  /// Formato guardado no aparelho.
  Map<String, Object?> paraLocal() => {...paraBanco(), 'pendente': pendente};

  factory Registro.doLocal(Map<String, Object?> m) {
    final r = Registro.doBanco(Map<String, dynamic>.from(m));
    return Registro(
      data: r.data,
      valores: r.valores,
      atualizadoEm: r.atualizadoEm,
      origem: r.origem,
      pendente: m['pendente'] == true,
    );
  }
}
