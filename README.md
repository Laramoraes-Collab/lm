# Prompt Studio AI — Creative Intelligence Hub

Estúdio digital para organizar o acervo de prompts e conhecimentos dos cursos de IA e transformá-lo em produção de imagens profissionais: biblioteca inteligente, estúdio de criação com fotos de referência, integração com OpenAI e Google Gemini (Nano Banana), preservação de identidade, laboratório de upscale, projetos, referências visuais e controle de qualidade.

## Status atual — Fase 0 (planejamento + fundação de dados)

| Entrega | Estado |
|---|---|
| Análise do acervo real (3.242 prompts, 5 fontes, 106 módulos, 51 modalidades) | ✅ [`docs/relatorio-importacao.md`](docs/relatorio-importacao.md) |
| Arquitetura, módulos, fluxos, provedores, segurança e LGPD | ✅ [`docs/01-arquitetura.md`](docs/01-arquitetura.md) |
| MVP, backlog priorizado e critérios de aceitação | ✅ [`docs/02-mvp-backlog.md`](docs/02-mvp-backlog.md) |
| Dependências externas e custos estimados | ✅ [`docs/03-dependencias-e-custos.md`](docs/03-dependencias-e-custos.md) |
| Esquema do banco (PostgreSQL + pgvector + RLS), testado em Postgres 16 | ✅ [`supabase/migrations/0001_init.sql`](supabase/migrations/0001_init.sql) |
| Importador da planilha-índice (categorias, duplicatas, parâmetros técnicos) | ✅ [`scripts/import_acervo.py`](scripts/import_acervo.py) |
| Passo a passo de contas e chaves | ✅ [`docs/04-passo-a-passo-contas.md`](docs/04-passo-a-passo-contas.md) |
| Aplicação web (Next.js) | ⏳ próxima etapa |

## Como rodar o importador

1. No Google Sheets, abra a planilha-índice → *Arquivo → Fazer download → CSV* (aba "Índice").
2. Execute:
   ```bash
   python3 scripts/import_acervo.py caminho/Indice.csv
   ```
3. Saídas: `data/acervo/prompts.jsonl` e `data/acervo/sources.json` (fora do git) e `docs/relatorio-importacao.md`.

## Direitos autorais e privacidade

Os textos dos prompts pertencem às autoras dos cursos e são de uso pessoal. A pasta `data/` está no `.gitignore` e **não é enviada ao repositório**. Fotos de pessoas ficarão em armazenamento privado, com consentimento registrado por projeto.
