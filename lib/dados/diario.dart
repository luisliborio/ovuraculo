import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast.dart';

import '../campos.dart';
import 'ciclos.dart';
import 'registro.dart';
import 'remoto.dart';

enum EstadoSync { sincronizado, enviando, pendente, semConexao }

/// Guarda os registros no aparelho e sincroniza com o banco online.
///
/// Toda alteração é gravada primeiro no aparelho, então dá para registrar sem
/// internet. O envio acontece logo depois, e de novo sempre que o app volta
/// para a frente. Em conflito, vale a edição mais recente.
class Diario extends ChangeNotifier {
  Diario(
    this._db,
    this._remoto, {
    this.espera = const Duration(milliseconds: 1200),
  });

  final Database _db;
  final Remoto? _remoto;
  final Duration espera;
  final _registros = stringMapStoreFactory.store('registros');
  final _meta = StoreRef<String, String>('meta');

  final Map<String, Registro> _dias = {};
  EstadoSync _estado = EstadoSync.sincronizado;
  Timer? _timer;
  Future<void>? _emCurso;
  bool _descartado = false;

  Map<String, Registro> get dias => Map.unmodifiable(_dias);
  EstadoSync get estado => _estado;

  /// Por que o último envio falhou, quando o banco respondeu com um erro. Nulo
  /// quando deu certo ou quando faltou conexão.
  String? get recusa => _recusa;
  String? _recusa;

  Registro dia(String chave) => _dias[chave] ?? Registro(data: chave);

  Future<void> carregar() async {
    for (final r in await _registros.find(_db)) {
      _dias[r.key] = Registro.doLocal(r.value);
    }
    _atualizarEstado();
    notifyListeners();
  }

  Future<void> alterar(String chave, Map<String, Object?> valores) =>
      _gravar(dia(chave).com(valores));

  /// Abrir o app já registra o dia de hoje como normal, se ele ainda não tem
  /// registro. A hora gravada é o começo do dia, para que qualquer anotação
  /// feita em outro aparelho, e que ainda não chegou aqui, valha mais.
  Future<void> abrirDia(DateTime hoje) async {
    final chave = chaveDoDia(hoje);
    if (_dias.containsKey(chave)) return;
    await _gravar(
      Registro(data: chave).com({
        campoNormal: true,
      }, agora: DateTime(hoje.year, hoje.month, hoje.day)),
    );
  }

  /// Marca uma menstruação antiga, do início ao fim. Dias já anotados ganham só
  /// a menstruação; os outros ficam como "passado", sem mais nada informado.
  Future<void> informarMenstruacao(DateTime inicio, DateTime fim) async {
    for (var d = diaDe(inicio); !d.isAfter(diaDe(fim)); d = mais(d, 1)) {
      final r = dia(chaveDoDia(d));
      if (menstruou(r)) continue;
      await _gravar(
        r.com({
          menstruacao.id: true,
          'fluxo': null,
        }, origem: r.registrado ? r.origem : 'passado'),
      );
    }
  }

  /// Só dias informados como menstruação antiga podem ser apagados por aqui.
  bool podeApagar(Periodo p) => _diasDe(p).every((r) => r.passado);

  Future<void> apagarMenstruacao(Periodo p) async {
    for (final r in _diasDe(p).where((r) => r.passado).toList()) {
      await _gravar(r.com({menstruacao.id: false}, origem: r.origem));
    }
  }

  Iterable<Registro> _diasDe(Periodo p) sync* {
    for (var d = p.inicio; !d.isAfter(p.fim); d = mais(d, 1)) {
      final r = dia(chaveDoDia(d));
      if (menstruou(r)) yield r;
    }
  }

  Future<void> _gravar(Registro r) async {
    _dias[r.data] = r;
    _estado = EstadoSync.pendente;
    notifyListeners();
    await _registros.record(r.data).put(_db, r.paraLocal());
    if (_remoto != null) _agendar();
  }

  void _agendar() {
    if (_descartado) return;
    _timer?.cancel();
    _timer = Timer(espera, sincronizar);
  }

  /// Envia o que está pendente e traz o que mudou no banco.
  Future<void> sincronizar() {
    return _emCurso ??= _sincronizar().whenComplete(() => _emCurso = null);
  }

  Future<void> _sincronizar() async {
    final remoto = _remoto;
    if (remoto == null || _descartado) return;
    _estado = EstadoSync.enviando;
    notifyListeners();
    try {
      final enviados = _dias.values.where((r) => r.pendente).toList();
      await remoto.enviar([for (final r in enviados) r.paraBanco()]);
      for (final r in enviados) {
        // Se mudou durante o envio, continua pendente.
        if (identical(_dias[r.data], r)) await _guardar(r.enviado());
      }

      final novos = await remoto.buscarDesde(
        await _meta.record('ultimo_recebido').get(_db),
      );
      for (final linha in novos) {
        final r = Registro.doBanco(linha);
        final local = _dias[r.data];
        if (local == null || r.atualizadoEm.isAfter(local.atualizadoEm)) {
          await _guardar(r);
        }
      }
      if (novos.isNotEmpty) {
        await _meta
            .record('ultimo_recebido')
            .put(_db, novos.last['recebido_em'] as String);
      }
      _recusa = null;
      _atualizarEstado();
    } catch (e) {
      _recusa = motivoDaRecusa(e);
      _estado = EstadoSync.semConexao;
    }
    if (!_descartado) notifyListeners();
  }

  Future<void> _guardar(Registro r) async {
    _dias[r.data] = r;
    await _registros.record(r.data).put(_db, r.paraLocal());
  }

  /// Dias alterados aqui que o banco online ainda não recebeu.
  int get pendentes => _dias.values.where((r) => r.pendente).length;

  /// Para de sincronizar, apaga a cópia local e fecha o banco local.
  Future<void> apagarLocal() async {
    _descartado = true;
    _timer?.cancel();
    await _emCurso;
    await _registros.delete(_db);
    await _meta.delete(_db);
    await _db.close();
  }

  void _atualizarEstado() {
    _estado = pendentes > 0 ? EstadoSync.pendente : EstadoSync.sincronizado;
  }

  @override
  void dispose() {
    _descartado = true;
    _timer?.cancel();
    super.dispose();
  }
}
