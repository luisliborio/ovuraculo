import 'dart:js_interop';

import 'lembretes.dart';

Aparelho aparelhoAtual() => _Navegador();

/// As funções de web/lembrete.js.
@JS('lembrete')
external _Js get _js;

extension type _Js(JSObject _) implements JSObject {
  external String situacao();
  external String fuso();
  external String? lerHora();
  external void guardarHora(String? h);
  external JSPromise<JSString?> atual();
  external JSPromise<JSString> ligar(String chave);
  external JSPromise<JSAny?> desligar();
}

class _Navegador implements Aparelho {
  @override
  Situacao get situacao => switch (_js.situacao()) {
    'pronto' => Situacao.pronto,
    'instalar' => Situacao.instalar,
    'bloqueado' => Situacao.bloqueado,
    _ => Situacao.semSuporte,
  };
  @override
  String get fuso => _js.fuso();
  @override
  String? get hora => _js.lerHora();
  @override
  set hora(String? h) => _js.guardarHora(h);

  @override
  Future<Inscricao?> atual() async {
    final s = (await _js.atual().toDart)?.toDart;
    return s == null ? null : Inscricao.doJson(s);
  }

  @override
  Future<Inscricao> ligar(String chave) async =>
      Inscricao.doJson((await _js.ligar(chave).toDart).toDart);

  @override
  Future<void> desligar() => _js.desligar().toDart;
}
