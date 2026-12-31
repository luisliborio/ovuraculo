import '../campos.dart';
import 'registro.dart';

/// Tudo aqui é calculado de novo a partir dos registros, sempre: incluir ou
/// corrigir um dia antigo muda os ciclos e as previsões na hora.

/// Datas sem hora e em UTC, para as contas não errarem no horário de verão.
DateTime diaDaChave(String chave) => DateTime.parse('${chave}T00:00:00Z');
DateTime diaDe(DateTime d) => DateTime.utc(d.year, d.month, d.day);
DateTime mais(DateTime d, int dias) => d.add(Duration(days: dias));
int diasEntre(DateTime de, DateTime ate) => ate.difference(de).inDays;

/// Dia em que a menstruação conta. Escape sozinho não conta.
bool menstruou(Registro r) =>
    r[menstruacao.id] == true && r['fluxo'] != 'escape';

/// Uma menstruação: do primeiro ao último dia.
class Periodo {
  const Periodo(this.inicio, this.fim);
  final DateTime inicio, fim;
  int get dias => diasEntre(inicio, fim) + 1;
}

/// Duração mínima e máxima de um ciclo que entra nas contas. São os limites do
/// estudo que dá o ponto de partida da previsão (Bull e outros, 2019). Acima
/// disso, o mais provável é faltar uma menstruação no registro.
const cicloMinimo = 15, cicloMaximo = 50;

/// Até dois dias sem marcar não separam uma menstruação em duas.
const _falhaPermitida = 2;

/// As menstruações registradas, da mais antiga à mais nova. Um sangramento que
/// começa menos de [cicloMinimo] dias depois do início de uma menstruação não
/// abre outro ciclo.
List<Periodo> menstruacoes(Iterable<Registro> registros) {
  final dias = [
    for (final r in registros)
      if (menstruou(r)) diaDaChave(r.data),
  ]..sort();
  final lista = <Periodo>[];
  DateTime? inicio, fim;
  void fechar() {
    if (inicio == null) return;
    if (lista.isEmpty || diasEntre(lista.last.inicio, inicio) >= cicloMinimo) {
      lista.add(Periodo(inicio, fim!));
    }
  }

  for (final d in dias) {
    if (fim == null || diasEntre(fim, d) > _falhaPermitida + 1) {
      fechar();
      inicio = d;
    }
    fim = d;
  }
  fechar();
  return lista;
}

/// Um ciclo completo: do início de uma menstruação à véspera da seguinte.
class Ciclo {
  const Ciclo(this.periodo, this.proximo);
  final Periodo periodo;

  /// Início da menstruação seguinte.
  final DateTime proximo;

  DateTime get inicio => periodo.inicio;
  int get duracao => diasEntre(inicio, proximo);
  bool get valido => duracao <= cicloMaximo;
}

List<Ciclo> ciclosCompletos(List<Periodo> m) => [
  for (var i = 0; i + 1 < m.length; i++) Ciclo(m[i], m[i + 1].inicio),
];
