import 'dart:js_interop';

/// As funções de web/atualizar.js.
@JS('atualizacao')
external _Js get _js;

extension type _Js(JSObject _) implements JSObject {
  external JSPromise<JSString> procurar();
  external void aplicar();
}

/// 'nova' (já baixada), 'atual' ou 'falhou'.
Future<String> procurarVersao() async => (await _js.procurar().toDart).toDart;
void aplicarVersao() => _js.aplicar();
