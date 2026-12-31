import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../campos.dart';
import '../dados/diario.dart';
import '../dados/registro.dart';
import '../tema.dart';
import 'datas.dart';
import 'escala.dart';
import 'opcoes.dart';

DateTime _mais(DateTime d, int dias) => DateTime(d.year, d.month, d.day + dias);

/// Dias de calendário entre duas datas, sem errar no horário de verão.
int _distancia(DateTime de, DateTime ate) => DateTime.utc(
  ate.year,
  ate.month,
  ate.day,
).difference(DateTime.utc(de.year, de.month, de.day)).inDays;

String _diaSemana(DateTime d) => semana[d.weekday % 7];

/// Tela de registro diário: uma tela só, com rolagem, cada toque já salvo.
class TelaRegistro extends StatefulWidget {
  const TelaRegistro({super.key, required this.diario, this.hoje});

  final Diario diario;

  /// Só para testes.
  final DateTime Function()? hoje;

  @override
  State<TelaRegistro> createState() => _TelaRegistroState();
}

class _TelaRegistroState extends State<TelaRegistro>
    with WidgetsBindingObserver {
  late DateTime _hoje = _agora();
  late DateTime _dia = _hoje;

  /// Fluxo e dor de um interruptor desligado, para voltarem se ele for ligado
  /// de novo. Indexado por dia e situação.
  final Map<String, Map<String, Object?>> _desligados = {};

  DateTime _agora() => _mais((widget.hoje ?? DateTime.now)(), 0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _abrirHoje();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _abrirHoje() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) widget.diario.abrirDia(_hoje);
  });

  /// O app pode ficar aberto de um dia para o outro.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final agora = _agora();
    if (agora == _hoje) return;
    setState(() {
      _hoje = agora;
      _dia = agora;
    });
    _abrirHoje();
  }

  void _irPara(DateTime d) {
    if (d.isAfter(_hoje)) return;
    setState(() => _dia = d);
  }

  void _avisar(String texto, {VoidCallback? desfazer}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(texto),
          duration: Duration(milliseconds: desfazer == null ? 800 : 5000),
          persist: false,
          behavior: SnackBarBehavior.floating,
          width: desfazer == null ? 120 : 320,
          action: desfazer == null
              ? null
              : SnackBarAction(label: 'Desfazer', onPressed: desfazer),
        ),
      );
  }

  Future<void> _alterar(String chave, Map<String, Object?> valores) async {
    await widget.diario.alterar(chave, valores);
    _avisar('Salvo');
  }

  void _mudarSituacao(Registro r, Situacao s, bool ligar) {
    final memoria = '${r.data}-${s.id}';
    final detalhes = [s.dor, if (s.id == menstruacao.id) 'fluxo'];
    if (ligar) {
      _alterar(r.data, {s.id: true, ...?_desligados.remove(memoria)});
    } else {
      _desligados[memoria] = {for (final d in detalhes) d: r[d]};
      _alterar(r.data, {s.id: false, for (final d in detalhes) d: null});
    }
  }

  void _mudarNormal(Registro r) {
    if (!r.temAnotacao) {
      _alterar(r.data, {campoNormal: !r.tudoNormal});
      return;
    }
    widget.diario.alterar(r.data, {
      for (final c in campos) c.id: c.padrao,
      campoNormal: true,
    });
    _avisar(
      'Anotações apagadas',
      desfazer: () => widget.diario.alterar(r.data, r.valores),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.diario,
      builder: (context, _) {
        final chave = chaveDoDia(_dia);
        final r = widget.diario.dia(chave);
        return LayoutBuilder(
          builder: (context, limites) {
            final sobra = limites.maxWidth - larguraConteudo;
            final margem = sobra > 0 ? sobra / 2 : 0.0;
            return CustomScrollView(
              key: ValueKey(chave),
              slivers: [
                SliverAppBar(
                  pinned: true,
                  toolbarHeight: 138,
                  automaticallyImplyLeading: false,
                  titleSpacing: margem,
                  title: _Cabecalho(
                    dia: _dia,
                    hoje: _hoje,
                    registrado: r.registrado,
                    diario: widget.diario,
                    aoMudar: _irPara,
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(margem + 14, 0, margem + 14, 32),
                  sliver: SliverList.list(children: _blocos(r)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  List<Widget> _blocos(Registro r) {
    void mudar(String campo, Object? valor) => _alterar(r.data, {campo: valor});
    return [
      _Cartao(
        filho: _Interruptor(
          rotulo: _dia == _hoje ? 'Tudo normal hoje' : 'Tudo normal neste dia',
          ajuda: r.temAnotacao
              ? 'Desmarcado porque há anotações'
              : r.tudoNormal
              ? 'Nada a anotar? Pode fechar, já está salvo'
              : 'Dia ainda não registrado',
          ligado: r.tudoNormal,
          aoMudar: (_) => _mudarNormal(r),
        ),
      ),
      _Cartao(
        titulo: 'Dores',
        nota: '0 é sem dor, 4 é a pior',
        filho: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final s in situacoes) ...[
              _Interruptor(
                key: ValueKey(s.id),
                rotulo: s.rotulo,
                ligado: r[s.id] == true,
                aoMudar: (v) => _mudarSituacao(r, s, v),
              ),
              if (r[s.id] == true) ...[
                if (s.id == menstruacao.id) ...[
                  const _Rotulo('Fluxo'),
                  EscolhaUnica(
                    opcoes: fluxos,
                    valor: r['fluxo'] as String?,
                    aoEscolher: (v) => mudar('fluxo', v),
                    podeLimpar: true,
                  ),
                  if (r['fluxo'] == 'escape')
                    const _Rotulo('Escape não conta como início do ciclo.'),
                  const SizedBox(height: 8),
                ],
                _Dor(
                  rotulo: s.rotuloDor,
                  campo: s.dor,
                  registro: r,
                  aoMudar: mudar,
                ),
                const SizedBox(height: 12),
              ],
              const Divider(height: 1),
            ],
            const SizedBox(height: 8),
            _Dor(
              rotulo: 'Dor pélvica',
              ajuda: 'fora dessas situações',
              destaque: true,
              campo: 'dor_pelvica',
              registro: r,
              aoMudar: mudar,
            ),
            const SizedBox(height: 4),
          ],
        ),
      ),
      _Cartao(
        titulo: 'Marcadores',
        nota: _contagem(r, marcadores),
        filho: Column(
          children: [
            for (final c in marcadores)
              LinhaComLuz(
                rotulo: c.rotulo,
                ligada: r[c.id] == true,
                aoMudar: (v) => mudar(c.id, v),
              ),
          ],
        ),
      ),
      _Cartao(
        titulo: 'Intestino',
        filho: EscolhaUnica(
          opcoes: intestinos,
          valor: r['intestino'] as String?,
          aoEscolher: (v) => mudar('intestino', v),
        ),
      ),
      _Cartao(
        titulo: 'Remédios',
        nota: _contagem(r, remedios),
        filho: PainelDeOpcoes(
          opcoes: [for (final c in remedios) c.rotulo],
          marcada: (i) => r[remedios[i].id] == true,
          aoMudar: (i, v) => mudar(remedios[i].id, v),
        ),
      ),
      _Cartao(
        titulo: 'Observação',
        filho: _Texto(
          key: ValueKey('obs-${r.data}'),
          valor: r['obs'] as String,
          // Preso ao dia do campo: um texto salvo ao trocar de dia continua
          // indo para o dia certo.
          aoAlterar: (v) => mudar('obs', v),
        ),
      ),
    ];
  }

  String _contagem(Registro r, List<Campo> lista) {
    final n = lista.where((c) => r[c.id] == true).length;
    return n == 0 ? '' : '$n marcado${n == 1 ? '' : 's'}';
  }
}

class _Cartao extends StatelessWidget {
  const _Cartao({this.titulo, this.nota = '', required this.filho});
  final String? titulo;
  final String nota;
  final Widget filho;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 16,
          vertical: titulo == null ? 6 : 14,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (titulo != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Expanded(child: Text(titulo!, style: t.titleMedium)),
                    Expanded(
                      flex: 2,
                      child: Text(
                        nota,
                        textAlign: TextAlign.end,
                        style: t.bodySmall?.copyWith(
                          fontSize: 13,
                          color: cores.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            filho,
          ],
        ),
      ),
    );
  }
}

class _Rotulo extends StatelessWidget {
  const _Rotulo(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Text(
      texto,
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );
}

class _Interruptor extends StatelessWidget {
  const _Interruptor({
    super.key,
    required this.rotulo,
    this.ajuda,
    required this.ligado,
    required this.aoMudar,
  });
  final String rotulo;
  final String? ajuda;
  final bool ligado;
  final ValueChanged<bool> aoMudar;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(
      rotulo,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
    ),
    subtitle: ajuda == null
        ? null
        : Text(ajuda!, style: const TextStyle(fontSize: 13)),
    value: ligado,
    onChanged: aoMudar,
  );
}

/// Nome da dor, "limpar" quando há uma nota, e a barra.
class _Dor extends StatelessWidget {
  const _Dor({
    required this.rotulo,
    this.ajuda,
    this.destaque = false,
    required this.campo,
    required this.registro,
    required this.aoMudar,
  });
  final String rotulo;
  final String? ajuda;
  final bool destaque;
  final String campo;
  final Registro registro;
  final void Function(String campo, Object? valor) aoMudar;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final valor = registro[campo] as int?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rotulo,
                      style: destaque
                          ? const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            )
                          : TextStyle(
                              fontSize: 14,
                              color: cores.onSurfaceVariant,
                            ),
                    ),
                    if (ajuda != null)
                      Text(
                        ajuda!,
                        style: TextStyle(
                          fontSize: 13,
                          color: cores.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              if (valor != null)
                TextButton(
                  onPressed: () => aoMudar(campo, null),
                  child: Text('limpar', semanticsLabel: 'Limpar $rotulo'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        BarraDeslizante.dor(
          key: ValueKey('barra-$campo'),
          rotulo: rotulo,
          valor: valor,
          aoEscolher: (v) => aoMudar(campo, v),
        ),
      ],
    );
  }
}

class _Cabecalho extends StatelessWidget {
  const _Cabecalho({
    required this.dia,
    required this.hoje,
    required this.registrado,
    required this.diario,
    required this.aoMudar,
  });

  final DateTime dia, hoje;
  final bool registrado;
  final Diario diario;
  final ValueChanged<DateTime> aoMudar;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cores = Theme.of(context).colorScheme;
    final dif = _distancia(dia, hoje);
    final titulo = switch (dif) {
      0 => 'Hoje',
      1 => 'Ontem',
      _ => '${_diaSemana(dia)} ${dia.day}/${dia.month}',
    };
    final sub =
        '${dif < 2 ? '${_diaSemana(dia)}, ' : ''}${dia.day} de ${meses[dia.month - 1]}'
        ' · ${registrado ? 'registrado' : 'não registrado'}';
    // Faixa de 7 dias terminando hoje, ou centrada no dia escolhido.
    final fim = dif >= 3 ? _mais(dia, 3) : hoje;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Image.asset(
                'assets/ovo.png',
                width: 34,
                height: 40,
                semanticLabel: 'Ovuráculo',
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titulo, style: t.headlineSmall),
                    Text(
                      sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodySmall?.copyWith(
                        color: cores.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              _IconeSync(diario: diario),
              IconButton.outlined(
                tooltip: 'Dia anterior',
                onPressed: () => aoMudar(_mais(dia, -1)),
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton.outlined(
                tooltip: 'Próximo dia',
                onPressed: dif <= 0 ? null : () => aoMudar(_mais(dia, 1)),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var k = 6; k >= 0; k--)
                Expanded(child: _botaoDoDia(_mais(fim, -k))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _botaoDoDia(DateTime d) => _DiaDaSemana(
    dia: d,
    selecionado: d == dia,
    registro: diario.dia(chaveDoDia(d)),
    aoTocar: () => aoMudar(d),
  );
}

/// Um dia da faixa: a maior dor colorida, um aro verde se foi registrado sem
/// dor, e uma gota se houve menstruação.
class _DiaDaSemana extends StatelessWidget {
  const _DiaDaSemana({
    required this.dia,
    required this.selecionado,
    required this.registro,
    required this.aoTocar,
  });

  final DateTime dia;
  final bool selecionado;
  final Registro registro;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cores = tema.colorScheme;
    final dor = registro.maiorDor;
    final menstruada = registro[menstruacao.id] == true;
    return Semantics(
      button: true,
      selected: selecionado,
      label:
          '${dia.day} de ${meses[dia.month - 1]}, '
          '${registro.registrado ? 'registrado' : 'não registrado'}'
          '${dor == null ? '' : ', dor $dor'}${menstruada ? ', menstruação' : ''}',
      excludeSemantics: true,
      onTap: aoTocar,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: aoTocar,
        child: Container(
          padding: const EdgeInsets.only(top: 4, bottom: 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selecionado ? cores.primary : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_diaSemana(dia), style: tema.textTheme.labelMedium),
              const SizedBox(height: 2),
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: dor == null
                      ? cores.surfaceContainerHighest
                      : coresDor[dor],
                  border: dor == null && registro.registrado
                      ? Border.all(color: corLigado, width: 2)
                      : null,
                ),
                child: Text(
                  '${dor ?? dia.day}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: dor == null
                        ? cores.onSurface
                        : const Color(0xFF1B1F27),
                  ),
                ),
              ),
              Icon(
                Icons.water_drop,
                size: 11,
                color: menstruada
                    ? corMenstruacao(tema.brightness)
                    : Colors.transparent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconeSync extends StatelessWidget {
  const _IconeSync({required this.diario});
  final Diario diario;

  @override
  Widget build(BuildContext context) {
    final (icone, texto) = switch (diario.estado) {
      EstadoSync.sincronizado => (
        Icons.cloud_done_outlined,
        'Tudo salvo online',
      ),
      EstadoSync.enviando => (Icons.cloud_upload_outlined, 'Enviando…'),
      EstadoSync.pendente => (
        Icons.cloud_queue,
        'Salvo no aparelho; envio em seguida',
      ),
      EstadoSync.semConexao => (
        Icons.cloud_off_outlined,
        diario.recusa == null
            ? 'Sem conexão: salvo no aparelho, envio depois'
            : 'Salvo no aparelho, mas o banco recusou: ${diario.recusa}',
      ),
    };
    return IconButton(
      tooltip: texto,
      icon: Icon(icone, size: 20),
      onPressed: () {
        diario.sincronizar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(texto), duration: const Duration(seconds: 2)),
        );
      },
    );
  }
}

class _Texto extends StatefulWidget {
  const _Texto({super.key, required this.valor, required this.aoAlterar});
  final String valor;
  final ValueChanged<String> aoAlterar;

  @override
  State<_Texto> createState() => _TextoState();
}

class _TextoState extends State<_Texto> with WidgetsBindingObserver {
  late final _ctrl = TextEditingController(text: widget.valor);
  Timer? _espera;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  /// Ao sair do app o texto é salvo na hora, sem esperar a pausa.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _salvar();
  }

  @override
  void didUpdateWidget(_Texto old) {
    super.didUpdateWidget(old);
    // Texto novo vindo de fora: mostra, a menos que haja algo não salvo aqui.
    if (old.valor != widget.valor && _ctrl.text == old.valor) {
      _ctrl.text = widget.valor;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // Fora da montagem da tela, que não pode ser avisada agora.
    if (_mudou) {
      final texto = _ctrl.text, salvar = widget.aoAlterar;
      scheduleMicrotask(() => salvar(texto));
    }
    _espera?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  bool get _mudou => _ctrl.text != widget.valor;

  void _salvar() {
    _espera?.cancel();
    if (_mudou) widget.aoAlterar(_ctrl.text);
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _ctrl,
      minLines: 3,
      maxLines: 8,
      // Salva sozinho depois de uma pausa na digitação.
      onChanged: (_) {
        _espera?.cancel();
        _espera = Timer(const Duration(milliseconds: 1000), _salvar);
      },
      textCapitalization: TextCapitalization.sentences,
      decoration: const InputDecoration(
        hintText: 'Algo que valha lembrar sobre o dia',
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      onTapOutside: (_) {
        _salvar();
        FocusScope.of(context).unfocus();
      },
    );
  }
}
