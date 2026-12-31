import '../campos.dart';
import 'ciclos.dart';
import 'registro.dart';

/// Uma linha do mapa de sintomas. Em dores, o valor é a média de 0 a 4; nos
/// outros, a parte dos dias registrados (0 a 1) em que apareceu.
class Medida {
  const Medida(this.rotulo, this.ler, {this.dor = false});
  final String rotulo;
  final bool dor;

  /// Nulo quando o dia não diz nada sobre esta medida.
  final double? Function(Registro) ler;
}

double _sim(bool v) => v ? 1 : 0;

final medidas = <Medida>[
  // Num dia registrado sem nota, a dor pélvica conta como zero. As das
  // situações só contam quando houve nota.
  Medida(
    'Dor pélvica',
    (r) => ((r['dor_pelvica'] as int?) ?? 0).toDouble(),
    dor: true,
  ),
  for (final s in situacoes)
    Medida(s.rotuloDor, (r) => (r[s.dor] as int?)?.toDouble(), dor: true),
  for (final c in marcadores) Medida(c.rotulo, (r) => _sim(r[c.id] == true)),
  Medida('Intestino preso', (r) => _sim(r['intestino'] == 'preso')),
  Medida('Intestino solto', (r) => _sim(r['intestino'] == 'solto')),
  for (final c in remedios) Medida(c.rotulo, (r) => _sim(r[c.id] == true)),
];

typedef Celula = ({double valor, int dias});

/// Sintomas por dia do ciclo, juntando todos os ciclos.
class MapaDeSintomas {
  MapaDeSintomas._(this.dias, this._celulas);

  /// Quantos registros há em cada dia do ciclo (índice 0 = dia 1).
  final List<int> dias;
  final List<List<Celula?>> _celulas;

  Celula? celula(int medida, int dia) => _celulas[medida][dia];
  bool get vazio => dias.isEmpty;

  factory MapaDeSintomas(Iterable<Registro> registros, List<Periodo> m) {
    final porDia = <int, List<Registro>>{};
    for (final r in registros) {
      if (!r.registrado || r.passado) continue;
      final d = diaDaChave(r.data);
      Periodo? ciclo;
      for (final p in m) {
        if (!p.inicio.isAfter(d)) ciclo = p;
      }
      if (ciclo == null) continue;
      final n = diasEntre(ciclo.inicio, d);
      if (n < cicloMaximo) (porDia[n] ??= []).add(r);
    }
    if (porDia.isEmpty) return MapaDeSintomas._([], []);
    final total = porDia.keys.reduce((a, b) => a > b ? a : b) + 1;
    return MapaDeSintomas._(
      [for (var i = 0; i < total; i++) porDia[i]?.length ?? 0],
      [
        for (final medida in medidas)
          [
            for (var i = 0; i < total; i++)
              _media([
                for (final r in porDia[i] ?? const <Registro>[]) ?medida.ler(r),
              ]),
          ],
      ],
    );
  }

  static Celula? _media(List<double> v) => v.isEmpty
      ? null
      : (valor: v.reduce((a, b) => a + b) / v.length, dias: v.length);
}
