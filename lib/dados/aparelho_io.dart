import 'lembretes.dart';

/// Fora do navegador (nos testes) não há lembrete.
Aparelho aparelhoAtual() => _SemLembrete();

class _SemLembrete implements Aparelho {
  @override
  Situacao get situacao => Situacao.semSuporte;
  @override
  String get fuso => 'UTC';
  @override
  String? hora;
  @override
  Future<Inscricao?> atual() async => null;
  @override
  Future<Inscricao> ligar(String chave) => throw UnsupportedError('lembrete');
  @override
  Future<void> desligar() async {}
}
