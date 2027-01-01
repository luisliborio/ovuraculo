{{flutter_js}}
{{flutter_build_config}}

// Sem "serviceWorkerSettings", que é o padrão do Flutter: ele removeria o nosso
// sw.js a cada abertura, e com ele a inscrição do lembrete e o modo sem internet.
_flutter.loader.load();
