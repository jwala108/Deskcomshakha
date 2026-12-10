# Política de segurança

## Se você achou uma chave ou senha neste repositório

1. **Não abra issue pública nem PR com o valor.**
2. Avise o mantenedor pelo canal privado do GitHub: aba **Security → Report a vulnerability** (se estiver ativa), ou pelo e-mail do mantenedor no perfil.
3. Diga o arquivo e o commit, sem colar o valor inteiro.

## O que o mantenedor faz

- Rotaciona a chave no provedor (Supabase, OpenAI, Resend etc.) antes de qualquer outra coisa.
- Remove o valor do código atual.
- Se o valor ficou no histórico, decide com o dono se reescreve o histórico.

## Regras para contribuir

- Nunca commite `.env`, `.env.local` ou backups `env-*.bak`. Só os templates `.env.example` e `.env.*.example`, com valores vazios ou de exemplo.
- Antes de abrir PR, rode `scripts/checar-segredos.sh origin/main`. Ele procura padrões de chave no seu diff.
- Não coloque segredo em logs, em mensagens de commit nem em descrição de PR.
