import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../dados/diario.dart';
import '../dados/fabrica_io.dart'
    if (dart.library.js_interop) '../dados/fabrica_web.dart';
import '../dados/remoto.dart';
import '../tema.dart';
import 'registro.dart';

/// Abre o diário de quem entrou e mostra as abas do app.
class Casca extends StatefulWidget {
  const Casca({super.key});

  @override
  State<Casca> createState() => _CascaState();
}

class _CascaState extends State<Casca> with WidgetsBindingObserver {
  Diario? _diario;
  late String _banco;
  int _aba = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _abrir();
  }

  Future<void> _abrir() async {
    final cliente = Supabase.instance.client;
    _banco = 'ovuraculo_${cliente.auth.currentUser!.id}.db';
    final db = await abrirBancoLocal(_banco);
    final diario = Diario(db, RemotoSupabase(cliente));
    await diario.carregar();
    if (!mounted) {
      diario.dispose();
      return;
    }
    setState(() => _diario = diario);
    diario.sincronizar();
  }

  /// Sai da conta e apaga a cópia local: o aparelho pode ser de outra pessoa.
  Future<void> _sair() async {
    final diario = _diario!;
    await diario.sincronizar();
    if (!mounted) return;
    if (diario.pendentes > 0) {
      final sair = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Sair sem enviar tudo?'),
          content: Text(
            'Dias que ainda não foram enviados: ${diario.pendentes}. '
            'Ao sair, os dados deste aparelho são apagados e essas '
            'mudanças se perdem. Verifique a conexão antes.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Ficar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sair mesmo assim'),
            ),
          ],
        ),
      );
      if (sair != true) return;
    }
    await diario.apagarLocal();
    try {
      // Os dados já foram apagados; aqui some o arquivo vazio. Outra aba
      // aberta pode segurar o arquivo, e isso não deve impedir a saída.
      await apagarBancoLocal(_banco).timeout(const Duration(seconds: 3));
    } catch (_) {}
    await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _diario?.sincronizar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _diario?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final diario = _diario;
    if (diario == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return MolduraDoApp(
      aba: _aba,
      aoMudar: (i) => setState(() => _aba = i),
      child: switch (_aba) {
        0 => TelaRegistro(diario: diario),
        1 => const _Previsoes(),
        _ => _Ajustes(diario: diario, aoSair: _sair),
      },
    );
  }
}

const _abas = [
  (Icons.edit_note, 'Registro'),
  (Icons.auto_awesome_outlined, 'Previsões'),
  (Icons.settings_outlined, 'Ajustes'),
];

/// O menu em volta das telas: embaixo no celular, ao lado no computador.
class MolduraDoApp extends StatelessWidget {
  const MolduraDoApp({
    super.key,
    required this.aba,
    required this.aoMudar,
    required this.child,
  });
  final int aba;
  final ValueChanged<int> aoMudar;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width < larguraComputador) {
      return Scaffold(
        body: SafeArea(bottom: false, child: child),
        bottomNavigationBar: NavigationBar(
          selectedIndex: aba,
          onDestinationSelected: aoMudar,
          destinations: [
            for (final (icone, nome) in _abas)
              NavigationDestination(icon: Icon(icone), label: nome),
          ],
        ),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            NavigationRail(
              selectedIndex: aba,
              onDestinationSelected: aoMudar,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final (icone, nome) in _abas)
                  NavigationRailDestination(
                    icon: Icon(icone),
                    label: Text(nome),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

class _Previsoes extends StatelessWidget {
  const _Previsoes();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/ovo.png', width: 96, height: 112),
            const SizedBox(height: 20),
            Text(
              'O oráculo ainda está se preparando',
              style: t.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'As previsões chegam na próxima versão, e vão usar o que já '
              'estiver registrado.',
              style: t.bodyLarge,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _Ajustes extends StatelessWidget {
  const _Ajustes({required this.diario, required this.aoSair});
  final Diario diario;
  final Future<void> Function() aoSair;

  @override
  Widget build(BuildContext context) {
    final email = Supabase.instance.client.auth.currentUser?.email ?? '';
    return ListenableBuilder(
      listenable: diario,
      builder: (context, _) {
        final total = diario.dias.values.where((r) => r.registrado).length;
        final pendentes = diario.pendentes;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: larguraConteudo),
            child: ListView(
              padding: const EdgeInsets.all(8),
              children: [
                ListTile(title: const Text('Conta'), subtitle: Text(email)),
                ListTile(
                  title: const Text('Dias registrados'),
                  subtitle: Text(
                    '$total no total · '
                    '${pendentes == 0 ? 'tudo enviado' : '$pendentes aguardando envio'}',
                  ),
                  trailing: IconButton(
                    tooltip: 'Sincronizar agora',
                    icon: const Icon(Icons.sync),
                    onPressed: diario.sincronizar,
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: const Text('Sair'),
                  onTap: aoSair,
                ),
                const ListTile(subtitle: Text('Versão $versao')),
              ],
            ),
          ),
        );
      },
    );
  }
}
