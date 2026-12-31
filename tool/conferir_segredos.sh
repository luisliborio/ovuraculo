#!/usr/bin/env bash
# Confere os segredos SUPABASE_URL e SUPABASE_PUBLISHABLE_KEY antes de gerar o
# site, e escreve os valores já limpos no arquivo $1. O site é público: um valor
# errado (uma senha, a chave secreta) não pode ir parar nele.
# As mensagens dizem o que está errado, sem mostrar o valor.
set -euo pipefail
url=$(printf '%s' "${SUPABASE_URL:-}" | tr -d '[:space:]"'"'")
chave=$(printf '%s' "${SUPABASE_PUBLISHABLE_KEY:-}" | tr -d '[:space:]"'"'")
erro() { echo "::error::$1"; exit 1; }

# O código do projeto tem 20 letras e números. Aceita só o código, o endereço
# com ou sem https:// e caminho, e o endereço do painel.
c='[a-z0-9]{20}'
if [[ $url =~ ^https://($c)\.supabase\.co/?$ ]]; then
  forma='no formato esperado'
elif [[ $url =~ ^$c$ ]]; then
  BASH_REMATCH[1]=$url
  forma='só com o código do projeto (corrigido aqui)'
elif [[ $url =~ ^(https?://)?($c)\.supabase\.co(/.*)?$ ]]; then
  BASH_REMATCH[1]=${BASH_REMATCH[2]}
  forma='sem https:// ou com um caminho a mais (corrigido aqui)'
elif [[ $url =~ ^(https://)?supabase\.com/dashboard/project/($c)([/?#].*)?$ ]]; then
  BASH_REMATCH[1]=${BASH_REMATCH[2]}
  forma='com o endereço do painel (corrigido aqui)'
elif [[ -z $url ]]; then
  erro 'SUPABASE_URL está vazio ou não foi criado.'
elif [[ $url == sb_* || $url == eyJ* ]]; then
  erro 'SUPABASE_URL contém uma chave, e não o endereço do projeto.'
elif [[ $url == postgres* ]]; then
  erro 'SUPABASE_URL contém a conexão direta do banco, e não o endereço do projeto.'
else
  erro 'SUPABASE_URL não parece um endereço do Supabase (https://CODIGO.supabase.co).'
fi
echo "SUPABASE_URL: $forma."
codigo=${BASH_REMATCH[1]}

case $chave in
  sb_publishable_?*) echo 'SUPABASE_PUBLISHABLE_KEY: no formato esperado.' ;;
  '') erro 'SUPABASE_PUBLISHABLE_KEY está vazio ou não foi criado.' ;;
  sb_secret_*) erro 'SUPABASE_PUBLISHABLE_KEY contém a chave SECRETA. Use a que começa com sb_publishable_.' ;;
  *) erro 'SUPABASE_PUBLISHABLE_KEY não começa com sb_publishable_.' ;;
esac

{
  echo "SUPABASE_URL=https://$codigo.supabase.co"
  echo "SUPABASE_PUBLISHABLE_KEY=$chave"
} > "$1"
