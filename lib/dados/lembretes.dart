import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'remoto.dart';

/// O que o navegador deste aparelho permite.
enum Situacao { pronto, instalar, bloqueado, semSuporte }

/// O endereço deste aparelho no serviço de notificações, com as chaves que
/// cifram a mensagem.
class Inscricao {
  const Inscricao(this.endpoint, this.p256dh, this.auth);
  final String endpoint, p256dh, auth;

  factory Inscricao.doJson(String s) {
    final j = jsonDecode(s) as Map<String, dynamic>;
    final k = j['keys'] as Map<String, dynamic>;
    return Inscricao(
      j['endpoint'] as String,
      k['p256dh'] as String,
      k['auth'] as String,
    );
  }
}

/// O navegador. Interface para os testes usarem um falso.
abstract class Aparelho {
  Situacao get situacao;
  String get fuso;

  /// Horário escolhido (hh:mm), guardado aqui para o app saber que o lembrete
  /// deveria estar ligado mesmo se a inscrição se perder. Nulo = desligado.
  String? get hora;
  set hora(String? h);

  Future<Inscricao?> atual();

  /// Precisa ser chamado direto de um toque: é quando o iPhone aceita perguntar.
  Future<Inscricao> ligar(String chave);
  Future<void> desligar();
}

/// O lembrete deste aparelho como está no banco.
class Lembrete {
  const Lembrete({
    required this.hora,
    required this.fuso,
    this.teste = false,
    this.enviadoEm,
    this.erro,
  });
  final String hora, fuso;
  final bool teste;
  final DateTime? enviadoEm;
  final String? erro;
}

abstract class BancoLembretes {
  Future<String> chave();
  Future<Lembrete?> ler(String endpoint);
  Future<void> salvar(Inscricao i, String hora, String fuso);
  Future<void> pedirTeste(String endpoint);
  Future<void> apagar(String endpoint);
}

class LembretesSupabase implements BancoLembretes {
  LembretesSupabase(this._c);
  final SupabaseClient _c;

  @override
  Future<String> chave() async {
    final r = await _c.functions.invoke('lembrete', body: {'acao': 'chave'});
    return (r.data as Map)['chave'] as String;
  }

  @override
  Future<Lembrete?> ler(String endpoint) async {
    final l = await _c
        .from('lembretes')
        .select('hora, fuso, teste, enviado_em, erro')
        .eq('endpoint', endpoint)
        .maybeSingle();
    if (l == null) return null;
    return Lembrete(
      hora: (l['hora'] as String).substring(0, 5),
      fuso: l['fuso'] as String,
      teste: l['teste'] == true,
      enviadoEm: l['enviado_em'] == null
          ? null
          : DateTime.parse(l['enviado_em'] as String).toLocal(),
      erro: l['erro'] as String?,
    );
  }

  @override
  Future<void> salvar(Inscricao i, String hora, String fuso) =>
      _c.from('lembretes').upsert({
        'endpoint': i.endpoint,
        'p256dh': i.p256dh,
        'auth': i.auth,
        'hora': hora,
        'fuso': fuso,
      }, onConflict: 'user_id,endpoint');

  @override
  Future<void> pedirTeste(String endpoint) => _c
      .from('lembretes')
      .update({'teste': true, 'erro': null})
      .eq('endpoint', endpoint);

  @override
  Future<void> apagar(String endpoint) =>
      _c.from('lembretes').delete().eq('endpoint', endpoint);
}

/// Por que o lembrete não pôde ser ligado, em palavras.
String motivoDoLembrete(Object e) {
  if (motivoDaRecusa(e) case final m?) return 'Não deu certo: $m.';
  if (e is FunctionException) {
    return switch (e.status) {
      404 => 'Falta criar a função "lembrete" no Supabase.',
      401 => 'Falta desligar a verificação de JWT da função "lembrete".',
      _ => 'A função "lembrete" respondeu com erro ${e.status}.',
    };
  }
  if ('$e'.contains('NotAllowedError')) {
    return 'O pedido de permissão não foi aceito. Toque em "Ligar lembrete" '
        'de novo e escolha Permitir.';
  }
  return 'Não consegui falar com o servidor do lembrete. Verifique a conexão '
      'e, se ela estiver boa, se a função "lembrete" foi criada no Supabase.';
}

class Lembretes {
  Lembretes(this.aparelho, this.banco);
  final Aparelho aparelho;
  final BancoLembretes banco;

  /// Chamado ao abrir o app: se o lembrete deveria estar ligado mas a inscrição
  /// se perdeu (o iPhone às vezes a cancela), refaz; se o fuso mudou, corrige.
  Future<void> renovar() async {
    final hora = aparelho.hora;
    if (hora == null || aparelho.situacao != Situacao.pronto) return;
    try {
      var i = await aparelho.atual();
      final l = i == null ? null : await banco.ler(i.endpoint);
      if (l != null && l.fuso == aparelho.fuso) return;
      if (l == null) {
        final chave = await banco.chave();
        await aparelho.desligar();
        i = await aparelho.ligar(chave);
      }
      await banco.salvar(i!, hora, aparelho.fuso);
    } catch (_) {
      // Sem conexão, por exemplo: tenta na próxima vez que o app abrir.
    }
  }

  Future<Lembrete?> ler() async {
    final i = await aparelho.atual();
    return i == null ? null : banco.ler(i.endpoint);
  }

  Future<void> ligar(String chave, String hora) async {
    final i = await aparelho.ligar(chave);
    await banco.salvar(i, hora, aparelho.fuso);
    aparelho.hora = hora;
  }

  Future<void> mudarHora(String hora) async {
    await banco.salvar((await aparelho.atual())!, hora, aparelho.fuso);
    aparelho.hora = hora;
  }

  Future<void> testar() async =>
      banco.pedirTeste((await aparelho.atual())!.endpoint);

  Future<void> desligar() async {
    final i = await aparelho.atual();
    aparelho.hora = null;
    await aparelho.desligar();
    try {
      if (i != null) await banco.apagar(i.endpoint);
    } catch (_) {
      // Sem conexão: no próximo envio o serviço avisa que a inscrição acabou, e
      // a função apaga a linha.
    }
  }
}
