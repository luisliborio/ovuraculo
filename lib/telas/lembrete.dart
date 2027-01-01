import 'package:material_ui/material_ui.dart';

import '../dados/lembretes.dart';
import '../tema.dart';

/// Ajustes > Lembrete diário.
class TelaLembrete extends StatefulWidget {
  const TelaLembrete({
    super.key,
    required this.lembretes,
    this.intervalo = const Duration(seconds: 5),
  });
  final Lembretes lembretes;

  /// De quanto em quanto tempo confere se o teste já saiu.
  final Duration intervalo;

  @override
  State<TelaLembrete> createState() => _TelaLembreteState();
}

class _TelaLembreteState extends State<TelaLembrete> {
  late final Lembretes _l = widget.lembretes;
  late Situacao _situacao = _l.aparelho.situacao;
  late String _hora = _l.aparelho.hora ?? '21:00';
  String? _chave;
  Lembrete? _ligado;
  bool _carregando = true, _ocupado = false, _testando = false;
  String? _falha, _resultado;

  @override
  void initState() {
    super.initState();
    if (_situacao == Situacao.pronto) {
      _carregar();
    } else {
      _carregando = false;
    }
  }

  /// A chave é buscada antes do toque em "Ligar": o iPhone só mostra o pedido
  /// de permissão se ele for feito na hora do toque, sem esperar a internet.
  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _falha = null;
    });
    try {
      final l = await _l.ler();
      final chave = await _l.banco.chave();
      if (!mounted) return;
      _chave = chave;
      _ligado = l;
      if (l != null) _hora = l.hora;
    } catch (e) {
      if (mounted) _falha = motivoDoLembrete(e);
    }
    if (mounted) setState(() => _carregando = false);
  }

  Future<void> _fazer(Future<void> Function() acao) async {
    setState(() {
      _ocupado = true;
      _resultado = null;
    });
    try {
      await acao();
      _ligado = await _l.ler();
    } catch (e) {
      if (!mounted) return;
      _situacao = _l.aparelho.situacao;
      if (_situacao == Situacao.pronto) _resultado = motivoDoLembrete(e);
    }
    if (mounted) setState(() => _ocupado = false);
  }

  Future<void> _escolherHora() async {
    final p = _hora.split(':').map(int.parse).toList();
    final h = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: p[0], minute: p[1]),
      helpText: 'Horário do lembrete',
      builder: (context, filho) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: filho!,
      ),
    );
    if (h == null || !mounted) return;
    final nova =
        '${'${h.hour}'.padLeft(2, '0')}:${'${h.minute}'.padLeft(2, '0')}';
    if (_ligado == null) {
      setState(() => _hora = nova);
      return;
    }
    await _fazer(() => _l.mudarHora(nova));
    if (mounted && _ligado != null) setState(() => _hora = _ligado!.hora);
  }

  Future<void> _testar() async {
    final antes = _ligado?.enviadoEm;
    setState(() => _testando = true);
    await _fazer(_l.testar);
    if (!mounted) return;
    if (_resultado == null) {
      setState(
        () => _resultado =
            'Teste pedido. Chega em até 1 minuto, mesmo com o app fechado.',
      );
      // Acompanha por 2 minutos; o banco confere os pedidos a cada minuto.
      for (var i = 0; i < 24; i++) {
        await Future<void>.delayed(widget.intervalo);
        if (!mounted) return;
        final Lembrete? l;
        try {
          l = await _l.ler();
        } catch (_) {
          continue;
        }
        if (!mounted) return;
        if (l == null) {
          _ligado = null;
          _resultado = 'Este aparelho cancelou as notificações. Ligue de novo.';
          break;
        }
        if (l.erro != null) {
          _resultado = 'O envio falhou: ${l.erro}';
          break;
        }
        if (!l.teste && l.enviadoEm != antes) {
          _ligado = l;
          _resultado =
              'Teste enviado. Se ele não apareceu, confira se as notificações '
              'do Ovuráculo estão permitidas nos ajustes do aparelho.';
          break;
        }
        if (i == 23) {
          _resultado =
              'O teste ainda não saiu. Confira se o SQL do lembrete foi rodado '
              'e se a função "lembrete" está com a verificação de JWT desligada.';
        }
      }
    }
    setState(() => _testando = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Lembrete diário')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: larguraConteudo),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: _carregando
              ? const [Center(child: CircularProgressIndicator())]
              : _conteudo(context),
        ),
      ),
    ),
  );

  List<Widget> _conteudo(BuildContext context) {
    final aviso = switch (_situacao) {
      Situacao.instalar =>
        'No iPhone, o lembrete só funciona com o app na tela de início.\n\n'
            'No Safari, toque em Compartilhar, escolha "Adicionar à Tela de '
            'Início" e abra o Ovuráculo pelo ícone novo.',
      Situacao.bloqueado =>
        'As notificações do Ovuráculo estão bloqueadas neste aparelho.\n\n'
            'No iPhone, abra Ajustes > Notificações > Ovuráculo e permita. '
            'Depois feche e abra o app.',
      Situacao.semSuporte =>
        'Este navegador não recebe notificações. No iPhone é preciso ter o '
            'iOS 16.4 ou mais novo.',
      Situacao.pronto => _falha,
    };
    if (aviso != null) {
      return [
        Text(aviso),
        if (_falha != null) ...[
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: _carregar,
            child: const Text('Tentar de novo'),
          ),
        ],
      ];
    }
    final ligado = _ligado != null;
    final pequeno = Theme.of(context).textTheme.bodySmall;
    return [
      const Text(
        'Uma notificação por dia, só se o dia ainda não tiver anotação. '
        'O texto é discreto: "Como foi hoje? Toque para registrar."',
      ),
      const SizedBox(height: 16),
      Card(
        margin: EdgeInsets.zero,
        child: ListTile(
          leading: const Icon(Icons.schedule),
          title: const Text('Horário'),
          trailing: Text(
            _hora,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          onTap: _ocupado ? null : _escolherHora,
        ),
      ),
      const SizedBox(height: 16),
      if (!ligado)
        FilledButton.icon(
          icon: const Icon(Icons.notifications_active_outlined),
          label: const Text('Ligar lembrete'),
          onPressed: _ocupado
              ? null
              : () => _fazer(() => _l.ligar(_chave!, _hora)),
        )
      else ...[
        Row(
          children: [
            const Icon(Icons.check_circle, color: corLigado),
            const SizedBox(width: 8),
            Expanded(child: Text('Ligado neste aparelho, às $_hora.')),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton.tonalIcon(
          icon: const Icon(Icons.send_outlined),
          label: const Text('Enviar um teste'),
          onPressed: _ocupado || _testando ? null : _testar,
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _ocupado || _testando ? null : () => _fazer(_l.desligar),
          child: const Text('Desligar lembrete'),
        ),
      ],
      if (_resultado != null) ...[
        const SizedBox(height: 12),
        Text(_resultado!, style: pequeno),
      ] else if (_ligado?.erro case final e?) ...[
        const SizedBox(height: 12),
        Text('O último envio falhou: $e', style: pequeno),
      ],
    ];
  }
}
