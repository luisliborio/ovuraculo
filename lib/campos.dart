/// Catálogo dos campos do registro diário: nome da coluna no banco e valor de
/// um dia em que nada foi anotado.
library;

enum TipoCampo {
  /// Nota de dor de 0 a 4; nula quando não informada.
  dor,

  /// Sim ou não.
  marcador,

  /// Uma escolha de uma lista.
  escolha,

  /// Texto livre.
  texto,
}

class Campo {
  const Campo(this.id, this.rotulo, this.tipo, {this.padrao});

  final String id;
  final String rotulo;
  final TipoCampo tipo;
  final Object? padrao;
}

Campo _marcador(String id, String rotulo) =>
    Campo(id, rotulo, TipoCampo.marcador, padrao: false);

/// Confirmação de "Tudo normal". Não é uma anotação: qualquer anotação do dia
/// passa na frente dela.
const campoNormal = 'normal';

/// Uma situação com interruptor e barra de dor própria.
class Situacao {
  const Situacao(this.id, this.rotulo, this.dor, this.rotuloDor);
  final String id, rotulo, dor, rotuloDor;
}

const menstruacao = Situacao(
  'menstruacao',
  'Menstruação',
  'dor_menstruacao',
  'Dor na menstruação',
);

const situacoes = [
  menstruacao,
  Situacao('exercicio', 'Exercício', 'dor_exercicio', 'Dor no exercício'),
  Situacao('sexo', 'Sexo', 'dor_sexo', 'Dor no sexo'),
];

/// Valor no banco e texto na tela.
const fluxos = {
  'escape': 'Escape',
  'leve': 'Leve',
  'medio': 'Médio',
  'forte': 'Forte',
};
const intestinos = {'preso': 'Preso', 'normal': 'Normal', 'solto': 'Solto'};

final marcadores = [
  _marcador('dor_cabeca', 'Dor de cabeça'),
  _marcador('inchaco', 'Inchaço'),
  _marcador('dor_ovulacao', 'Dor na ovulação'),
  _marcador('estresse', 'Estresse'),
];

final remedios = [
  _marcador('dipirona', 'Dipirona'),
  _marcador('neosaldina', 'Neosaldina'),
  _marcador('ponstan', 'Ponstan'),
];

final campos = <Campo>[
  _marcador(campoNormal, 'Tudo normal'),
  for (final s in situacoes) ...[
    _marcador(s.id, s.rotulo),
    if (s.id == menstruacao.id)
      const Campo('fluxo', 'Fluxo', TipoCampo.escolha),
    Campo(s.dor, s.rotuloDor, TipoCampo.dor),
  ],
  const Campo('dor_pelvica', 'Dor pélvica', TipoCampo.dor),
  ...marcadores,
  const Campo('intestino', 'Intestino', TipoCampo.escolha, padrao: 'normal'),
  ...remedios,
  const Campo('obs', 'Observação', TipoCampo.texto, padrao: ''),
];
