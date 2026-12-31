const semana = ['dom', 'seg', 'ter', 'qua', 'qui', 'sex', 'sáb'];
const meses = [
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro',
];

/// 5/1, ou 5/1/25 quando o ano não é o de [hoje].
String curta(DateTime d, [DateTime? hoje]) =>
    '${d.day}/${d.month}'
    '${hoje == null || hoje.year == d.year ? '' : '/${d.year % 100}'}';

/// "12 a 20 de janeiro", "28 de janeiro a 5 de fevereiro".
String intervalo(DateTime a, DateTime b) => a == b
    ? '${a.day} de ${meses[a.month - 1]}'
    : a.month == b.month && a.year == b.year
    ? '${a.day} a ${b.day} de ${meses[b.month - 1]}'
    : '${a.day} de ${meses[a.month - 1]} a ${b.day} de ${meses[b.month - 1]}';

String quantos(int n, String um, String varios) => '$n ${n == 1 ? um : varios}';
String dias(int n) => quantos(n, 'dia', 'dias');
