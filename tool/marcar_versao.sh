#!/usr/bin/env bash
# Põe a versão no endereço dos programas do site (main.dart.js?v=0.1.2), para o
# navegador nunca juntar a página nova com um programa antigo que ele guardou.
set -euo pipefail
v=$1
site=${2:-build/web}
sed -i "s|\"mainJsPath\":\"main.dart.js\"|\"mainJsPath\":\"main.dart.js?v=$v\"|" "$site/flutter_bootstrap.js"
sed -i "s|src=\"flutter_bootstrap.js\"|src=\"flutter_bootstrap.js?v=$v\"|" "$site/index.html"
sed -i "s|<html lang=\"pt-BR\">|<html lang=\"pt-BR\" data-versao=\"$v\">|" "$site/index.html"
grep -q "data-versao=\"$v\"" "$site/index.html"
grep -q "main.dart.js?v=$v" "$site/flutter_bootstrap.js"
grep -q "flutter_bootstrap.js?v=$v" "$site/index.html"
