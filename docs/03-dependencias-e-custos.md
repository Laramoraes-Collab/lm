# Prompt Studio AI — Dependências externas e custos estimados

Versão 0.1 · 28/11/2026

> **Atenção:** os valores abaixo são **referências aproximadas** em dólar, tomadas das tabelas públicas que eu conhecia na data de elaboração. Preços e nomes de modelos de IA mudam com frequência. Confirme nas páginas oficiais de preço antes de contratar; o app guarda os preços na tabela `provider_pricing` justamente para que sejam atualizados sem mudar o código.

## 1. Dependências externas

| Dependência | Para quê | Obrigatória no MVP? | Credencial |
|---|---|---|---|
| Supabase | Banco Postgres, Auth, Storage, pgvector | Sim | URL do projeto + chave de serviço (somente servidor) |
| Vercel | Hospedagem do app Next.js | Sim (ou outro host Node) | Conta vinculada ao GitHub |
| OpenAI API | Geração/edição de imagens, embeddings, textos | Sim (pelo menos um provedor de imagem) | `OPENAI_API_KEY` |
| Google Gemini API (AI Studio ou Vertex AI) | Nano Banana (geração/edição), textos | Sim (para comparação) | `GEMINI_API_KEY` |
| Replicate (ou equivalente oficial) | Upscale generativo, restauração, remoção de fundo | Não — Fase 2 | `REPLICATE_API_TOKEN` |
| Google Drive (opcional) | Importar materiais da própria conta | Não — Fase 2 | OAuth da usuária |

Sem API oficial pública (fluxo manual "copiar + abrir"): Midjourney e ferramentas sem API aberta.

## 2. Infraestrutura (mensal)

| Item | Início (uso pessoal) | Uso profissional |
|---|---|---|
| Vercel | Hobby: grátis | Pro: ~US$ 20 |
| Supabase | Free: grátis (500 MB banco, 1 GB arquivos; pausa após inatividade) | Pro: ~US$ 25 (8 GB banco, 100 GB arquivos, backup diário) |
| Domínio próprio (opcional) | — | ~R$ 40/ano (.com.br) |
| **Total infraestrutura** | **US$ 0** | **~US$ 45/mês** |

Estimativa de armazenamento: 3.242 prompts ≈ 5 MB de texto + ~20 MB de embeddings. As imagens dominam: 1.000 imagens de ~3 MB ≈ 3 GB → exige o plano Pro do Supabase quando o volume de gerações crescer.

## 3. APIs de IA (por uso)

| Operação | Referência de preço | Custo exemplo |
|---|---|---|
| Embeddings do acervo inteiro (OpenAI `text-embedding-3-small`, ~US$ 0,02 / 1 M tokens) | ~1,5 M tokens | **< US$ 0,05 uma única vez** |
| Imagem OpenAI (`gpt-image-1`, 1024×1024) | baixa ~US$ 0,01 · média ~US$ 0,04 · alta ~US$ 0,17 por imagem (+ tokens das imagens de entrada em edições) | 100 imagens em alta ≈ US$ 17 |
| Imagem Gemini Nano Banana (`gemini-2.5-flash-image`) | ~US$ 0,04 por imagem | 100 imagens ≈ US$ 4 |
| Imagem Gemini Nano Banana Pro (`gemini-3-pro-image`) | ~US$ 0,13 (1K/2K) · ~US$ 0,24 (4K) por imagem | 100 imagens 2K ≈ US$ 13 |
| Texto (mentoria, otimização, tradução) — modelos "mini/flash" | centavos por centenas de interações | ~US$ 1–3/mês |
| Otimizar + traduzir os 3.242 prompts uma vez (Fase 2) | ~10 M tokens com modelo econômico | ~US$ 5–15 uma única vez |
| Upscale generativo (Real-ESRGAN via Replicate) | ~US$ 0,002–0,01 por imagem | 100 imagens < US$ 1 |
| Interpolação, conversão e ajustes locais (`sharp`) | Sem custo de API | US$ 0 |

## 4. Cenários mensais

| Cenário | Uso | Estimativa |
|---|---|---|
| Pessoal / estudo | 150 imagens (mix Nano Banana + OpenAI média), infra grátis | **~US$ 8–15/mês** |
| Profissional moderado | 600 imagens, 30% em alta qualidade / Pro, comparações, infra paga | **~US$ 90–140/mês** |
| Intenso / estúdio | 2.000 imagens, comparação frequente | **~US$ 250–400/mês** |

Recomendação: definir no app um **limite mensal de gastos** por provedor (alerta a 80%, bloqueio a 100%) — já previsto na tabela `provider_usage`.
