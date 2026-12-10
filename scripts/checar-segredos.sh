#!/usr/bin/env bash
# Procura padrões de segredo nos arquivos rastreados e no diff do PR.
# Uso: scripts/checar-segredos.sh [base-ref]   (sem base: varre a árvore atual)
# Saída mascarada. Exit 1 se achar algo fora de testes, docs e guias (esses têm exemplos).
set -u
padroes='eyJ[A-Za-z0-9_-]{20,}\.eyJ[A-Za-z0-9_-]{20,}|sb_secret_[A-Za-z0-9_-]{8,}|sk-ant-[A-Za-z0-9_-]{20,}|ghp_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}|AKIA[0-9A-Z]{16}|BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY|postgres(ql)?://[^ :]+:[^ @]{8,}@'
base="${1:-}"
if [ -n "$base" ]; then
  achados=$(git diff "$base"...HEAD -U0 | grep -E "^\+" | grep -E "$padroes" || true)
else
  achados=$(git grep -nE "$padroes" -- ':!*.test.*' ':!tests/' ':!docs/' ':!.agents/' ':!.claude/' ':!curso/' || true)
fi
if [ -n "$achados" ]; then
  echo "Possível segredo encontrado (valor mascarado):"
  echo "$achados" | sed -E 's/(.{12}).*/\1…[mascarado]/' | head -20
  exit 1
fi
echo "Nenhum padrão de segredo encontrado."
