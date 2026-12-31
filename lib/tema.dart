import 'package:material_ui/material_ui.dart';

/// Cores da escala de dor, do verde (0) ao vermelho (4).
const coresDor = <Color>[
  Color(0xFF63BE7B),
  Color(0xFFAFD081),
  Color(0xFFFBE283),
  Color(0xFFF9A873),
  Color(0xFFF8696B),
];

const corLigado = Color(0xFF2ECC71);

/// Menstruação e ovulação, em toda a tela. O par foi conferido para daltonismo.
Color corMenstruacao(Brightness b) =>
    b == Brightness.light ? const Color(0xFFC62A47) : const Color(0xFFE8546C);
Color corOvulacao(Brightness b) =>
    b == Brightness.light ? const Color(0xFF2A78D6) : const Color(0xFF4A90E2);

/// A partir desta largura o menu fica ao lado, e não embaixo.
const larguraComputador = 900.0;

/// Largura do conteúdo em telas grandes.
const larguraConteudo = 560.0;

const _semente = Color(0xFF86316B);

ThemeData tema(Brightness brilho) {
  final cores = ColorScheme.fromSeed(seedColor: _semente, brightness: brilho);
  final base = ThemeData(
    colorScheme: cores,
    useMaterial3: true,
    fontFamily: 'Inter',
  );
  TextStyle? titulo(TextStyle? s) =>
      s?.copyWith(fontFamily: 'Outfit', fontWeight: FontWeight.w600);
  final t = base.textTheme;
  TextStyle? justo(TextStyle? s) => s?.copyWith(letterSpacing: 0);
  return base.copyWith(
    textTheme: t.copyWith(
      bodyLarge: justo(t.bodyLarge),
      bodyMedium: justo(t.bodyMedium),
      bodySmall: justo(t.bodySmall),
      labelMedium: justo(t.labelMedium),
      headlineMedium: titulo(t.headlineMedium),
      headlineSmall: titulo(t.headlineSmall),
      titleMedium: titulo(t.titleMedium)?.copyWith(fontSize: 17),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: cores.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: cores.outlineVariant),
      ),
    ),
  );
}
