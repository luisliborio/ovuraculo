import 'package:sembast/sembast_memory.dart';

// O Ovuráculo só roda no navegador. Esta versão existe para os testes.

Future<Database> abrirBancoLocal(String nome) =>
    databaseFactoryMemory.openDatabase(nome);

Future<void> apagarBancoLocal(String nome) =>
    databaseFactoryMemory.deleteDatabase(nome);
