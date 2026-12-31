# Ovuráculo

Diário de ciclo menstrual: registra o dia em poucos segundos e prevê a próxima menstruação e a ovulação, com a probabilidade de cada faixa de dias.

É um site feito com [Flutter](https://flutter.dev) e [Supabase](https://supabase.com), que se instala na tela de início do iPhone. Dá para registrar sem internet, e o envio acontece depois.

As previsões são estimativas. **Não servem como método para evitar gravidez** nem substituem avaliação médica.

## Privacidade

O código é público, mas os dados não. Nenhum registro de saúde, senha ou chave secreta fica neste repositório. Os dados ficam só no banco, protegidos por regras que deixam cada pessoa ver apenas o que é seu (veja `supabase/migrations`). A dona dos registros pode criar links só de leitura, com senha, e desligá-los quando quiser.

## Estrutura

| Pasta | O que tem |
| --- | --- |
| `lib/campos.dart` | Lista única dos campos do registro diário |
| `lib/dados/` | Registro no aparelho e sincronização |
| `lib/telas/` | Telas |
| `supabase/migrations/` | Tabelas e regras de acesso do banco |
| `web/sw.js` | Abre o app sem internet |

## Configuração (uma vez)

1. **Banco:** no painel do Supabase, abra *SQL Editor*, cole cada arquivo de `supabase/migrations/` em ordem e clique em *Run*.
2. **Usuário:** em *Authentication > Users*, clique em *Add user > Create new user* e marque *Auto Confirm User*.
3. **Fechar cadastros:** em *Authentication > Sign In / Providers*, desligue *Allow new users to sign up*.
4. **Segredos do GitHub:** em *Settings > Secrets and variables > Actions*, crie `SUPABASE_URL` e `SUPABASE_PUBLISHABLE_KEY`.
5. **Site:** em *Settings > Pages*, escolha *Source: GitHub Actions*.

A cada mudança na branch `main`, o GitHub testa o código e publica o site.

## Desenvolvimento

```sh
flutter pub get
flutter test
flutter run -d chrome --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...
```
