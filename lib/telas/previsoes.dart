import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../dados/ciclos.dart';
import '../dados/previsao.dart';
import '../dados/registro.dart';
import '../dados/sintomas.dart';
import '../tema.dart';
import 'datas.dart';
import 'tabela.dart';

String _pct(double p) =>
    p > 0 && p < .01 ? 'menos de 1%' : '${(p * 100).round()}%';
String _num(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

/// Previsões, ciclos e sintomas. Recebe só os registros, então serve tanto
/// para o app quanto para um link de leitura.
class Previsoes extends StatelessWidget {
  const Previsoes({
    super.key,
    required this.registros,
    required this.hoje,
    this.aoInformar,
    this.mostrarObs = true,
  });
  final Iterable<Registro> registros;
  final DateTime hoje;
  final bool mostrarObs;

  /// Abre a tela de menstruações passadas. Nulo = só leitura.
  final VoidCallback? aoInformar;

  @override
  Widget build(BuildContext context) {
    final m = menstruacoes(registros);
    final ciclos = ciclosCompletos(m);
    return DefaultTabController(
      length: 4,
      child: Column(
        children: [
          const TabBar(
            labelPadding: EdgeInsets.symmetric(horizontal: 6),
            tabs: [
              Tab(text: 'Previsão'),
              Tab(text: 'Ciclos'),
              Tab(text: 'Sintomas'),
              Tab(text: 'Dados'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _Aba(_previsao(m)),
                _Aba(_ciclos(ciclos)),
                _Aba([_Sintomas(MapaDeSintomas(registros, m))]),
                AbaDados(registros: registros, mostrarObs: mostrarObs),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _previsao(List<Periodo> m) {
    final p = Previsao.calcular(m, hoje);
    if (p == null) {
      return [
        _Vazio(
          titulo: m.isEmpty
              ? 'O oráculo precisa de uma data'
              : 'Faz ${dias(diasEntre(m.last.inicio, hoje))} desde a última menstruação registrada',
          texto: m.isEmpty
              ? 'Informe as últimas menstruações, ou marque a próxima no '
                    'registro diário, e a previsão aparece aqui.'
              : 'Se houve outra depois de ${curta(m.last.inicio, hoje)}, informe '
                    'para a previsão voltar.',
          aoInformar: aoInformar,
        ),
      ];
    }
    return [
      _Hoje(p, m.last),
      _FaixaPrevista(
        titulo: 'Próxima menstruação',
        icone: Icons.water_drop,
        cor: corMenstruacao,
        previsao: p,
        faixa: p.faixaProxima,
        provavel: maisProvavel(p.proxima),
        nota: _atraso(p, m),
      ),
      _FaixaPrevista(
        titulo: 'Ovulação estimada',
        icone: Icons.egg_outlined,
        cor: corOvulacao,
        previsao: p,
        faixa: p.faixaOvulacao,
        provavel: maisProvavel(p.ovulacao),
      ),
      _DiaADia(p),
      _Nota(
        '${p.ciclosUsados == 0 ? 'Ainda sem ciclos completos, a previsão usa só a média das mulheres em geral.' : 'Baseada em ${quantos(p.ciclosUsados, 'ciclo registrado', 'ciclos registrados')} e na média das mulheres em geral.'}'
        ' As faixas ficam mais estreitas com o tempo, se os ciclos forem '
        'regulares. A ovulação é calculada só pelas datas e pode errar: não '
        'use para evitar gravidez.',
      ),
    ];
  }

  /// Compara hoje com a faixa que valia no começo do ciclo.
  String? _atraso(Previsao p, List<Periodo> m) {
    final fim = Previsao.calcular(m, p.inicio)!.faixaProxima.fim;
    final passou = diasEntre(p.data(fim), hoje);
    return passou <= 0
        ? null
        : 'Já passou ${dias(passou)} da faixa prevista no começo do ciclo.';
  }

  List<Widget> _ciclos(List<Ciclo> ciclos) {
    if (ciclos.isEmpty) {
      return [
        _Vazio(
          titulo: 'Nenhum ciclo completo ainda',
          texto:
              'Um ciclo vai do início de uma menstruação ao início da '
              'seguinte. Com duas registradas, ele aparece aqui.',
          aoInformar: aoInformar,
        ),
      ];
    }
    return [
      _Duracoes(ciclos),
      if (conferir(ciclos) case final c when c.length > 1)
        // A primeira previsão não sabia nada dela, então fica de fora.
        _Conferencias(c.sublist(1)),
    ];
  }
}

class _Aba extends StatelessWidget {
  const _Aba(this.filhos);
  final List<Widget> filhos;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, l) {
      final margem = math.max(14.0, (l.maxWidth - larguraConteudo) / 2);
      return ListView(
        padding: EdgeInsets.fromLTRB(margem, 12, margem, 32),
        children: filhos,
      );
    },
  );
}

class _Cartao extends StatelessWidget {
  const _Cartao({this.titulo, this.subtitulo, required this.filho});
  final String? titulo, subtitulo;
  final Widget filho;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (titulo != null) Text(titulo!, style: t.titleMedium),
            if (subtitulo != null) _Nota(subtitulo!, margem: 2),
            if (titulo != null) const SizedBox(height: 12),
            filho,
          ],
        ),
      ),
    );
  }
}

class _Nota extends StatelessWidget {
  const _Nota(this.texto, {this.margem = 4});
  final String texto;
  final double margem;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: margem),
    child: Text(
      texto,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        fontSize: 13,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

class _Vazio extends StatelessWidget {
  const _Vazio({required this.titulo, required this.texto, this.aoInformar});
  final String titulo, texto;
  final VoidCallback? aoInformar;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
      child: Column(
        children: [
          Image.asset('assets/ovo.png', width: 96, height: 112),
          const SizedBox(height: 20),
          Text(titulo, style: t.headlineSmall, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(texto, style: t.bodyLarge, textAlign: TextAlign.center),
          if (aoInformar != null) ...[
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: aoInformar,
              icon: const Icon(Icons.history),
              label: const Text('Informar menstruações passadas'),
            ),
          ],
        ],
      ),
    );
  }
}

class _Hoje extends StatelessWidget {
  const _Hoje(this.p, this.ultima);
  final Previsao p;
  final Periodo ultima;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return _Cartao(
      filho: Row(
        children: [
          Image.asset('assets/ovo.png', width: 62, height: 72),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Dia ${p.diaDoCiclo} do ciclo', style: t.headlineMedium),
                _Nota(
                  'Última menstruação: '
                  '${ultima.dias == 1 ? curta(ultima.inicio, p.hoje) : '${curta(ultima.inicio, p.hoje)} a ${curta(ultima.fim, p.hoje)}'}',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FaixaPrevista extends StatelessWidget {
  const _FaixaPrevista({
    required this.titulo,
    required this.icone,
    required this.cor,
    required this.previsao,
    required this.faixa,
    required this.provavel,
    this.nota,
  });
  final String titulo;
  final IconData icone;
  final Color Function(Brightness) cor;
  final Previsao previsao;
  final Faixa faixa;
  final int provavel;
  final String? nota;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = previsao;
    final falta = diasEntre(p.hoje, p.data(provavel));
    final quando = switch (falta) {
      0 => 'hoje',
      1 => 'amanhã',
      -1 => 'ontem',
      > 0 => 'em $falta dias',
      _ => 'há ${-falta} dias',
    };
    final passou = p.data(faixa.fim).isBefore(p.hoje);
    return _Cartao(
      filho: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, color: cor(Theme.of(context).brightness)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: t.titleMedium),
                const SizedBox(height: 4),
                Text(
                  intervalo(p.data(faixa.inicio), p.data(faixa.fim)),
                  style: t.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  '${_pct(faixa.chance)} de chance nesta faixa. Dia mais '
                  'provável: ${curta(p.data(provavel))}, $quando.',
                ),
                if (passou) const _Nota('Pelas datas, já deve ter passado.'),
                if (nota != null) _Nota(nota!),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Chance de cada dia, em duas faixas com o mesmo calendário.
class _DiaADia extends StatefulWidget {
  const _DiaADia(this.p);
  final Previsao p;

  @override
  State<_DiaADia> createState() => _DiaADiaState();
}

class _DiaADiaState extends State<_DiaADia> {
  DateTime? _dia;

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    final tema = Theme.of(context);
    final hoje = diasEntre(p.inicio, p.hoje);
    final de = math.min(hoje, p.faixaOvulacao.inicio - 1);
    final ate = math.max(p.faixaProxima.fim, p.faixaOvulacao.fim) + 3;
    final n = ate - de + 1;
    final escolhido = _dia == null ? null : diasEntre(p.inicio, _dia!);
    final ok = escolhido != null && escolhido >= de && escolhido <= ate;
    void escolher(double x, double largura) => setState(
      () => _dia = p.data(de + (x / largura * n).floor().clamp(0, n - 1)),
    );
    return _Cartao(
      titulo: 'Chance dia a dia',
      subtitulo: 'Toque ou arraste para ver um dia.',
      filho: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, l) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => escolher(d.localPosition.dx, l.maxWidth),
              onHorizontalDragUpdate: (d) =>
                  escolher(d.localPosition.dx, l.maxWidth),
              child: Semantics(
                label:
                    'Gráfico da chance de ovulação e de menstruação em cada '
                    'dia, de ${curta(p.data(de))} a ${curta(p.data(ate))}',
                child: CustomPaint(
                  size: Size(l.maxWidth, 190),
                  painter: _PintorDiaADia(
                    p: p,
                    de: de,
                    n: n,
                    hoje: hoje,
                    escolhido: ok ? escolhido : null,
                    esquema: tema.colorScheme,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            ok
                ? '${semana[_dia!.weekday % 7]}, ${curta(_dia!)}, dia ${escolhido + 1} do ciclo: '
                      'menstruação ${_pct(p.proxima[escolhido] ?? 0)}, '
                      'ovulação ${_pct(p.ovulacao[escolhido] ?? 0)}'
                : 'hoje, ${curta(p.hoje)}, dia ${hoje + 1} do ciclo',
            textAlign: TextAlign.center,
            style: tema.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _PintorDiaADia extends CustomPainter {
  _PintorDiaADia({
    required this.p,
    required this.de,
    required this.n,
    required this.hoje,
    required this.escolhido,
    required this.esquema,
  });
  final Previsao p;
  final int de, n, hoje;
  final int? escolhido;
  final ColorScheme esquema;

  @override
  void paint(Canvas c, Size s) {
    final passo = s.width / n;
    double x(int dia) => (dia - de) * passo;
    final maximo = [...p.proxima.values, ...p.ovulacao.values].reduce(math.max);
    const alto = 62.0;
    final linha = Paint()
      ..color = esquema.outlineVariant
      ..strokeWidth = 1;

    void coluna(int dia, Color cor) =>
        c.drawRect(Rect.fromLTWH(x(dia), 0, passo, 168), Paint()..color = cor);
    if (escolhido != null) {
      coluna(escolhido!, esquema.onSurface.withValues(alpha: .10));
    }

    void serie(String nome, Distribuicao d, Faixa f, Color cor, double topo) {
      _escrever(c, nome, Offset(0, topo + 8), esquema.onSurface, 13);
      final base = topo + 20 + alto;
      for (final MapEntry(key: dia, value: v) in d.entries) {
        if (dia < de || dia >= de + n) continue;
        final h = v / maximo * (alto - 4);
        if (h < .5) continue;
        c.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTRB(x(dia) + 1, base - h, x(dia + 1) - 1, base),
            topLeft: const Radius.circular(3),
            topRight: const Radius.circular(3),
          ),
          Paint()..color = f.contem(dia) ? cor : cor.withValues(alpha: .4),
        );
      }
      c.drawLine(Offset(0, base), Offset(s.width, base), linha);
    }

    final b = esquema.brightness;
    serie('Ovulação', p.ovulacao, p.faixaOvulacao, corOvulacao(b), 0);
    serie('Menstruação', p.proxima, p.faixaProxima, corMenstruacao(b), 86);

    // Hoje.
    final xh = x(hoje) + passo / 2;
    for (var y = 22.0; y < 168; y += 6) {
      // Sem riscar o nome da segunda faixa.
      if (y > 80 && y < 106) continue;
      c.drawLine(
        Offset(xh, y),
        Offset(xh, y + 3),
        Paint()
          ..color = esquema.onSurface
          ..strokeWidth = 1.2,
      );
    }
    _escrever(c, 'hoje', Offset(xh, 180), esquema.onSurface, 12, centro: true);
    // Segundas-feiras como marcas do calendário.
    var ultimo = xh;
    for (var dia = de; dia < de + n; dia++) {
      final d = p.data(dia), xd = x(dia) + passo / 2;
      if (d.weekday != DateTime.monday) continue;
      if ((xd - xh).abs() < 34 || (xd - ultimo).abs() < 34) continue;
      if (xd > s.width - 14) continue;
      _escrever(
        c,
        curta(d),
        Offset(xd, 180),
        esquema.onSurfaceVariant,
        12,
        centro: true,
      );
      ultimo = xd;
    }
  }

  void _escrever(
    Canvas c,
    String s,
    Offset o,
    Color cor,
    double tamanho, {
    bool centro = false,
  }) {
    final t = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(fontFamily: 'Inter', fontSize: tamanho, color: cor),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = centro ? math.max(0.0, o.dx - t.width / 2) : o.dx;
    t.paint(c, Offset(dx, o.dy - t.height / 2));
  }

  @override
  bool shouldRepaint(_PintorDiaADia old) => true;
}

class _Numero extends StatelessWidget {
  const _Numero(this.valor, this.rotulo);
  final String valor, rotulo;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(valor, style: Theme.of(context).textTheme.headlineSmall),
          _Nota(rotulo, margem: 0),
        ],
      ),
    ),
  );
}

class _Duracoes extends StatelessWidget {
  const _Duracoes(this.ciclos);
  final List<Ciclo> ciclos;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cor = corMenstruacao(tema.brightness);
    final validos = [
      for (final c in ciclos)
        if (c.valido) c.duracao,
    ];
    double media(Iterable<int> v) => v.reduce((a, b) => a + b) / v.length;
    final maior = ciclos.map((c) => math.min(c.duracao, cicloMaximo + 5));
    final escala = math.max(35, maior.reduce(math.max));
    return _Cartao(
      titulo: 'Duração dos ciclos',
      subtitulo:
          'Do mais novo ao mais antigo. A parte vermelha é a menstruação.',
      filho: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (validos.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Numero(_num(media(validos)), 'dias por ciclo, em média'),
                  _Numero(
                    '${validos.reduce(math.min)} a ${validos.reduce(math.max)}',
                    'dias, do menor ao maior',
                  ),
                  _Numero(
                    _num(media(ciclos.map((c) => c.periodo.dias))),
                    'dias de menstruação',
                  ),
                ],
              ),
            ),
          for (final c in ciclos.reversed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 62,
                    child: Text(
                      '${c.inicio.day}/${c.inicio.month}/${c.inicio.year % 100}',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, l) {
                        final passo = l.maxWidth / escala;
                        final total = math.min(c.duracao, escala);
                        return Align(
                          alignment: Alignment.centerLeft,
                          child: ClipRRect(
                            borderRadius: const BorderRadius.horizontal(
                              right: Radius.circular(4),
                            ),
                            child: SizedBox(
                              width: total * passo,
                              height: 18,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(
                                    width: c.periodo.dias * passo - 2,
                                    color: cor,
                                  ),
                                  const SizedBox(width: 2),
                                  Expanded(
                                    child: ColoredBox(
                                      color: tema.colorScheme.primary
                                          .withValues(
                                            alpha: c.valido ? .45 : .15,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  SizedBox(
                    width: 58,
                    child: Text(
                      dias(c.duracao),
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (validos.length < ciclos.length)
            const _Nota(
              'Os mais apagados passam de $cicloMaximo dias e ficam fora das '
              'contas: o mais provável é faltar uma menstruação no registro.',
              margem: 8,
            ),
        ],
      ),
    );
  }
}

class _Conferencias extends StatelessWidget {
  const _Conferencias(this.lista);
  final List<Conferencia> lista;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final acertos = lista.where((c) => c.acertou).length;
    final erro =
        lista.map((c) => c.erro.abs()).reduce((a, b) => a + b) / lista.length;
    return _Cartao(
      titulo: 'Previsto e acontecido',
      subtitulo:
          'O que o oráculo diria no começo de cada ciclo, conhecendo só os '
          'anteriores.',
      filho: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _Numero('$acertos de ${lista.length}', 'dentro da faixa'),
              _Numero(_num(erro), 'dias de diferença, em média'),
            ],
          ),
          const SizedBox(height: 10),
          for (final c in lista.reversed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Icon(
                    c.acertou ? Icons.check_circle : Icons.cancel_outlined,
                    size: 20,
                    color: c.acertou ? corLigado : esquema.onSurfaceVariant,
                    semanticLabel: c.acertou
                        ? 'Dentro da faixa'
                        : 'Fora da faixa',
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Veio em ${_ano(c.ciclo.proximo)}, '
                          '${switch (c.erro) {
                            0 => 'no dia previsto',
                            > 0 => '${dias(c.erro)} depois do previsto',
                            _ => '${dias(-c.erro)} antes do previsto',
                          }}',
                        ),
                        _Nota(
                          'Faixa prevista: '
                          '${curta(mais(c.ciclo.inicio, c.faixa.inicio))} a '
                          '${curta(mais(c.ciclo.inicio, c.faixa.fim))}',
                          margem: 0,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static String _ano(DateTime d) => '${d.day}/${d.month}/${d.year % 100}';
}

class _Sintomas extends StatefulWidget {
  const _Sintomas(this.mapa);
  final MapaDeSintomas mapa;

  @override
  State<_Sintomas> createState() => _SintomasState();
}

class _SintomasState extends State<_Sintomas> {
  /// Dia escolhido (0 = primeiro dia do ciclo).
  int? _dia;

  Color _cor(Medida m, Celula? c, ColorScheme e) {
    if (c == null) return Colors.transparent;
    if (!m.dor) {
      return c.valor == 0
          ? e.onSurface.withValues(alpha: .07)
          : e.primary.withValues(alpha: .25 + .75 * c.valor);
    }
    final i = c.valor.floor().clamp(0, coresDor.length - 1);
    return Color.lerp(
      coresDor[i],
      coresDor[math.min(i + 1, coresDor.length - 1)],
      c.valor - i,
    )!;
  }

  String _ler(Medida m, Celula? c) => c == null
      ? 'sem registro'
      : m.dor
      ? 'média ${_num(c.valor)} (${quantos(c.dias, 'registro', 'registros')})'
      : '${(c.valor * c.dias).round()} de ${quantos(c.dias, 'registro', 'registros')}';

  @override
  Widget build(BuildContext context) {
    final mapa = widget.mapa;
    if (mapa.vazio) {
      return const _Vazio(
        titulo: 'Ainda não há sintomas para comparar',
        texto:
            'Quando houver uma menstruação e dias registrados depois dela, as '
            'dores e os sintomas aparecem aqui por dia do ciclo.',
      );
    }
    final n = mapa.dias.length;
    // Só as linhas em que algo apareceu.
    final linhas = [
      for (var m = 0; m < medidas.length; m++)
        if ([for (var d = 0; d < n; d++) mapa.celula(m, d)]
            .any((c) => c != null && (c.valor > 0 || medidas[m].dor && m > 0)))
          m,
    ];
    if (linhas.isEmpty) {
      return const _Vazio(
        titulo: 'Nenhum sintoma até agora',
        texto: 'Todos os dias registrados depois da menstruação foram normais.',
      );
    }
    final colunas = math.max(n, 28);
    final dia = _dia != null && _dia! < n ? _dia : null;
    final e = Theme.of(context).colorScheme;
    final fraco = TextStyle(fontSize: 13, color: e.onSurfaceVariant);
    return _Cartao(
      titulo: 'Sintomas por dia do ciclo',
      subtitulo:
          'Todos os ciclos juntos, do dia 1 ao dia $colunas. Toque ou arraste '
          'para ver os números de um dia.',
      filho: LayoutBuilder(
        builder: (context, l) {
          void escolher(double x) => setState(
            () => _dia = (x / l.maxWidth * colunas).floor().clamp(0, n - 1),
          );
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => escolher(d.localPosition.dx),
            onHorizontalDragUpdate: (d) => escolher(d.localPosition.dx),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  dia == null
                      ? 'Dores: verde é 0, vermelho é 4. Os outros: quanto mais '
                            'forte a cor, mais vezes apareceu.'
                      : 'Dia ${dia + 1} do ciclo',
                  style: dia == null
                      ? fraco
                      : Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                for (final m in linhas) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          medidas[m].rotulo,
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                      if (dia != null)
                        Text(
                          _ler(medidas[m], mapa.celula(m, dia)),
                          style: fraco,
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Container(
                    height: 18,
                    margin: const EdgeInsets.only(bottom: 9),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var d = 0; d < colunas; d++)
                          Expanded(
                            child: Container(
                              margin: const EdgeInsets.symmetric(
                                horizontal: .75,
                              ),
                              decoration: BoxDecoration(
                                color: d < n
                                    ? _cor(medidas[m], mapa.celula(m, d), e)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(2.5),
                                border: d == dia
                                    ? Border.all(color: e.onSurface, width: 1.5)
                                    : null,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                SizedBox(
                  height: 18,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (var d = 0; d < colunas; d += d == 0 ? 6 : 7)
                        Positioned(
                          left: l.maxWidth * (d + .5) / colunas - 14,
                          width: 28,
                          child: Text(
                            '${d + 1}',
                            textAlign: TextAlign.center,
                            style: fraco.copyWith(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                ),
                const _Nota(
                  'Espaço vazio é dia sem registro. Menstruações passadas, '
                  'informadas só pelas datas, não entram aqui.',
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
