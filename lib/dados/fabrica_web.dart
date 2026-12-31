import 'package:sembast_web/sembast_web.dart';

Future<Database> abrirBancoLocal(String nome) =>
    databaseFactoryWeb.openDatabase(nome);

Future<void> apagarBancoLocal(String nome) =>
    databaseFactoryWeb.deleteDatabase(nome);
