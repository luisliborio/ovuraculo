#!/usr/bin/env bash
# Põe a versão no nome dos programas do site (main.dart.0.4.1.js). O GitHub Pages
# guarda cópias por até 10 minutos e ignora "?v=...": só um nome novo garante que
# a página nova nunca se junte com um programa antigo.
# Os nomes sem versão continuam existindo, para quem receber uma página antiga.
set -euo pipefail
v=$1
site=${2:-build/web}
# O Flutter usa este arquivo para remover o sw.js do site. Nunca queremos isso.
rm -f "$site/flutter_service_worker.js"
if grep -q "serviceWorkerSettings: {" "$site/flutter_bootstrap.js"; then exit 1; fi
for p in main.dart flutter_bootstrap atualizar lembrete; do
  cp "$site/$p.js" "$site/$p.$v.js"
done
sed -i "s|\"mainJsPath\":\"main.dart.js\"|\"mainJsPath\":\"main.dart.$v.js\"|" "$site/flutter_bootstrap.$v.js"
sed -i -E "s#src=\"(flutter_bootstrap|atualizar|lembrete)\.js\"#src=\"\1.$v.js\"#" "$site/index.html"
sed -i "s|<html lang=\"pt-BR\">|<html lang=\"pt-BR\" data-versao=\"$v\">|" "$site/index.html"
grep -q "data-versao=\"$v\"" "$site/index.html"
grep -q "main.dart.$v.js" "$site/flutter_bootstrap.$v.js"
for p in flutter_bootstrap atualizar lembrete; do
  grep -q "src=\"$p.$v.js\"" "$site/index.html"
done
