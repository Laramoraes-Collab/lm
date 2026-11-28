# Prompt Studio AI — Arquitetura e estrutura funcional

Versão 0.1 · 28/11/2026 · Status: **proposta para validação**

## 1. Princípios de projeto

| Princípio | Decisão prática |
|---|---|
| Rastreabilidade total | Todo conteúdo carrega `origin`: `original_curso`, `interpretacao_tecnica`, `sugestao_ia`, `autoral_usuaria` ou `extracao_automatica`. A interface mostra um selo diferente para cada um. |
| Nunca perder o original | O texto do curso é imutável. Otimizações, traduções e correções são **versões novas** (`prompt_versions`), nunca sobrescritas. |
| Base evolutiva | Novos cursos entram por **lotes de ingestão** (`ingestion_batches`) sem alterar código nem esquema. |
| Integração honesta | Cada provedor declara suas capacidades (máscara, múltiplas referências, tamanhos). O app não oferece o que o provedor não faz; quando não houver API, oferece "copiar prompt + abrir ferramenta". |
| Chaves só no servidor | Nenhuma chave de API no navegador. Chamadas a IA passam por rotas de servidor autenticadas. |
| Privacidade (LGPD) | Fotos de pessoas ficam em bucket privado, com URLs assinadas de curta duração, consentimento registrado por projeto e exclusão definitiva disponível. |

## 2. Stack tecnológica recomendada

| Camada | Tecnologia | Motivo |
|---|---|---|
| Frontend + backend | **Next.js 15 (App Router) + TypeScript** | Um único projeto, rotas de servidor para proteger as chaves, renderização rápida em celular. |
| UI | Tailwind CSS + shadcn/ui (Radix) | Componentes acessíveis, tema claro/escuro por tokens, fácil de aplicar a paleta off-white/bege/grafite/dourado fosco. |
| Banco de dados | **PostgreSQL (Supabase)** + extensão **pgvector** | Relacional (projetos, versões, fontes) + busca semântica no mesmo banco. |
| Autenticação | Supabase Auth (e-mail + link mágico; 2FA opcional) | Pronto, com Row Level Security (RLS) por usuária. |
| Arquivos | Supabase Storage (buckets privados) | Fotos, referências e resultados; URLs assinadas. |
| Busca semântica | Embeddings (OpenAI `text-embedding-3-small` ou Gemini embedding) em `vector(1536)` + busca textual `pg_trgm`/`tsvector` (português) | Busca híbrida: "foto de dentista sorrindo em consultório claro" encontra o prompt mesmo sem o título. |
| Processamento de imagem local | `sharp` (libvips) no servidor | Redimensionar, interpolar (Lanczos), converter PNG/JPEG/WebP, comprimir, ajustar contraste/cor — sem custo de API e sem "inventar" detalhes. |
| Upscale/restauração generativa | API oficial de terceiro (ex.: Replicate — Real-ESRGAN, CodeFormer/GFPGAN; ou equivalente) | Só no **modo generativo**, com autorização explícita. |
| Filas | Tarefas assíncronas via tabela `jobs` + Supabase Edge Functions/cron (ou Inngest) | Geração e ingestão longas não travam a tela. |
| Hospedagem | Vercel (app) + Supabase (dados) | Deploy contínuo a partir do GitHub; plano gratuito suficiente para iniciar. |
| Observabilidade | Logs de servidor + tabela `provider_usage` (custos) | Controle de consumo por provedor/modelo/projeto. |

Alternativa sem Supabase (se preferir tudo no Google): Firebase Auth + Firestore + Cloud Storage + Vertex AI Vector Search. Mantive Supabase porque o acervo é fortemente relacional (fontes → módulos → prompts → versões → gerações) e o pgvector evita um serviço extra.

## 3. Mapa de módulos

```mermaid
flowchart LR
  subgraph Conhecimento
    ING[Ingestão de materiais] --> KB[(Base de conhecimento)]
    KB --> BIB[Biblioteca de prompts]
    KB --> DIC[Dicas das Especialistas]
  end
  subgraph Criação
    BIB --> CON[Construtor de prompts]
    CON --> EST[Estúdio de criação]
    BIB --> EST
    REF[Acervo de referências visuais] --> EST
    ENG[Engenharia reversa] --> CON
    EST --> IA{{Camada de provedores IA}}
    IA --> RES[(Resultados)]
    RES --> QC[Controle de qualidade]
    QC -->|prompt corretivo| EST
    RES --> LAB[Laboratório de upscale/tratamento]
  end
  PRJ[Projetos e clientes] --- EST
  PRJ --- RES
  MEN[Mentoria inteligente] -.consulta.-> KB
  MEN -.contexto.-> EST
  DASH[Dashboard] -.lê.-> KB & PRJ & RES
```

Cada módulo é uma pasta independente (`src/modules/<modulo>`) com sua UI, rotas de servidor e consultas, compartilhando apenas o núcleo (`src/core`: autenticação, banco, storage, provedores, auditoria).

```
src/
  app/                     # rotas Next.js (páginas e /api)
  core/
    db/                    # cliente Supabase, tipos gerados
    auth/
    storage/               # upload, URLs assinadas, EXIF strip
    providers/             # camada de IA (ver §5)
    audit/                 # activity_log, provider_usage
  modules/
    dashboard/  library/  builder/  studio/  identity/
    lab/  mentor/  references/  projects/  reverse/  qc/  ingestion/
supabase/migrations/       # esquema versionado
scripts/                   # importadores e utilitários
```

## 4. Modelo de dados (resumo)

O esquema completo está em [`supabase/migrations/0001_init.sql`](../supabase/migrations/0001_init.sql).

```mermaid
erDiagram
  SOURCES ||--o{ SOURCE_MODULES : tem
  SOURCE_MODULES ||--o{ PROMPTS : origina
  INGESTION_BATCHES ||--o{ PROMPTS : importou
  CATEGORIES ||--o{ PROMPTS : classifica
  PROMPTS ||--o{ PROMPT_VERSIONS : versiona
  PROMPTS }o--o{ TAGS : marca
  PROMPTS }o--o{ VISUAL_REFS : vincula
  SOURCES ||--o{ KNOWLEDGE_ITEMS : ensina
  PROJECTS ||--o{ ASSETS : contem
  PROJECTS ||--o{ GENERATIONS : produz
  PROMPT_VERSIONS ||--o{ GENERATIONS : usada_em
  GENERATIONS ||--o{ GENERATION_INPUTS : recebe
  GENERATION_INPUTS }o--|| ASSETS : referencia
  GENERATIONS ||--o{ ASSETS : gera
  ASSETS ||--o{ ENHANCEMENTS : tratada_em
  ASSETS ||--o{ QC_REVIEWS : avaliada_em
  GENERATIONS ||--o{ PROVIDER_USAGE : custa
```

Pontos-chave:
- **`prompts`** guarda metadados (título, categoria, fonte, módulo, avaliação, favorito). O texto mora em **`prompt_versions`** (`kind`: `original`, `otimizado`, `pt`, `en`, `negativo`, `corretivo`; `origin` obrigatória). A versão `original` é protegida por trigger contra alteração.
- **`content_hash`** (texto normalizado) + `dup_group` identificam duplicatas e variações sem apagar nada.
- **`knowledge_items`** guarda técnicas, dicas e regras extraídas dos materiais, com fonte, módulo, página/minuto e `origin` — alimenta "Dicas das Especialistas" e a Mentoria.
- **`assets`** é a tabela única de arquivos (foto da cliente, referência, resultado, versão tratada), com `role` (referência facial, corporal, cabelo, …), `consent_id` e `parent_asset_id` (preservação do original no laboratório).
- **`generations`** registra provedor, modelo, prompt efetivamente enviado, parâmetros, status, erro, custo estimado e real; `comparison_group` liga gerações lado a lado.

## 5. Camada de provedores de IA

Interface única no servidor (`src/core/providers`):

```ts
interface ImageProvider {
  id: 'openai' | 'gemini' | string;
  capabilities(model: string): {
    textToImage: boolean; imageEdit: boolean; maskEdit: boolean;
    maxReferenceImages: number; sizes: string[]; aspectRatios: string[];
    negativePrompt: boolean; // nenhum dos dois aceita campo separado -> convertido em restrições no texto
  };
  adaptPrompt(input: StudioRequest): AdaptedPrompt;  // reescreve papéis das imagens, limites, idioma
  generate(req: AdaptedPrompt): Promise<GenerationResult>;
  estimateCost(req: AdaptedPrompt): CostEstimate;     // tabela de preços versionada em provider_pricing
}
```

| Provedor | Uso | Observações de capacidade (confirmar na documentação oficial vigente) |
|---|---|---|
| OpenAI — Images API (`gpt-image-1` e sucessores) | Texto→imagem, edição com várias imagens de entrada, **edição com máscara** | Aceita máscara PNG com transparência na área a editar. |
| Google Gemini — família Nano Banana (`gemini-2.5-flash-image`, Nano Banana Pro / `gemini-3-pro-image`) | Texto→imagem, edição conversacional, múltiplas imagens de referência | Edição semântica por instrução (sem máscara binária); marca d'água SynthID nas saídas. |
| OpenAI / Gemini — modelos de texto | Mentoria, otimização de prompts, tradução, engenharia reversa (visão), QC assistido | Mesmo `adapter`, interface `TextProvider`. |
| Manual (fallback) | Ferramentas sem API oficial (ex.: Midjourney) | Botão "Copiar prompt adaptado + abrir ferramenta"; o resultado pode ser enviado de volta ao projeto por upload. Nunca simula integração. |

**Montagem do prompt no Estúdio** — `adaptPrompt` gera um bloco estruturado:
1. Mapa das imagens anexadas ("Imagem 1 = referência facial; Imagem 2 = vestuário; …"), na ordem enviada à API.
2. Bloco de preservação de identidade (módulo 9), quando ativado.
3. Prompt escolhido (versão selecionada) com as edições em tempo real.
4. Restrições (o "prompt negativo" convertido em instruções "não…", pois nenhum dos dois provedores tem campo separado).
5. Parâmetros nativos (tamanho/proporção/qualidade) enviados como parâmetros da API, não como texto, quando o provedor suportar.

**Comparação lado a lado**: uma requisição cria duas `generations` com o mesmo `comparison_group`, executadas em paralelo; a tela mostra custo, tempo e resultado de cada uma.

## 6. Ingestão contínua de materiais

```mermaid
flowchart TD
  A[Novo material: planilha, PDF, DOCX, imagem, transcrição] --> B[Upload ou link do Google Drive]
  B --> C[Lote de ingestão criado]
  C --> D[Extração: texto / OCR / tabela]
  D --> E[Separação: prompts x técnicas x dicas]
  E --> F[Normalização + hash]
  F --> G{Já existe?}
  G -->|idêntico| H[Agrupa como duplicata]
  G -->|parecido| I[Marca como variação / complementar]
  G -->|contradiz técnica existente| J[Fila de revisão: contradição]
  G -->|novo| K[Cria prompt + versão original]
  H & I & J & K --> L[Embeddings + sugestão de categoria e tags]
  L --> M[Revisão da usuária: aprovar / corrigir]
  M --> N[(Base de conhecimento)]
```

- **Fase 1 (MVP):** importação da planilha-índice (já testada: `scripts/import_acervo.py`, 3.242 prompts) e de novos CSV/XLSX no mesmo padrão de 9 colunas da aba "Padrão".
- **Fase 2:** PDF/DOCX/Google Docs com extração assistida por IA (o modelo propõe; a usuária aprova). Conteúdo extraído por IA entra como `interpretacao_tecnica` até ser conferido.
- **Fase 3:** imagens (OCR de capturas de tela), transcrições de vídeo/áudio.
- O app **não faz login** em Hotmart/Kiwify/sites de cursos; os links ficam como referência. Os materiais entram por upload ou Google Drive da própria usuária.

## 7. Fluxos de navegação principais

```mermaid
flowchart LR
  D[Dashboard] --> B[Biblioteca]
  B -->|Usar no estúdio| S[Estúdio]
  D -->|Busca inteligente| B
  S --> U[Anexar fotos + definir papel de cada uma]
  U --> P[Editar prompt em tempo real + preservação de identidade]
  P --> V{Validação: conflitos/redundâncias}
  V --> G[Escolher provedor: 1 ou 2 para comparar]
  G --> R[Resultados]
  R --> Q[Checklist de qualidade]
  Q -->|Aprovar| PJ[Projeto: aprovadas]
  Q -->|Corrigir| P
  R --> L[Laboratório: upscale/tratamento]
```

Navegação: menu lateral retrátil (Dashboard, Biblioteca, Construtor, Estúdio, Referências, Projetos, Laboratório, Mentoria, Configurações). No celular vira barra inferior com 5 atalhos + menu. Layout em colunas que se reorganizam para telas dobráveis (breakpoints por largura do container, não só do dispositivo).

## 8. Segurança, privacidade e direitos autorais

- **Chaves de API**: em variáveis de ambiente do servidor (Vercel). Opcionalmente a usuária cadastra a própria chave em Configurações; ela é cifrada (pgsodium/Vault do Supabase) e nunca volta ao navegador.
- **RLS** em todas as tabelas: cada registro tem `owner_id`; políticas `owner_id = auth.uid()`.
- **Fotos de pessoas**: bucket privado; remoção de metadados EXIF/GPS no upload; registro de consentimento (`consents`) por pessoa retratada/projeto; exclusão em cascata de projeto apaga arquivos do storage.
- **LGPD**: exportação completa do acervo (JSON + ZIP de imagens), exclusão de conta e dados, registro de atividades, finalidade declarada por projeto. As APIs usadas devem ser configuradas sem retenção para treinamento (as APIs pagas da OpenAI e do Gemini, por padrão, não treinam com dados enviados — confirmar os termos vigentes antes do lançamento).
- **Direitos autorais dos cursos**: o acervo é de uso pessoal da compradora; o repositório **não versiona** os textos dos prompts (pasta `data/` no `.gitignore`); o app não publica nem compartilha prompts de curso externamente.
- **Backup**: backup diário do Postgres (Supabase Pro) + exportação manual sob demanda.

## 9. Funcionalidades por estado (legenda usada no backlog)

| Estado | Significado |
|---|---|
| ✅ Concluída | Implementada e testada. |
| 🟡 Em andamento | Parcial. |
| ⏳ Pendente | Planejada, não iniciada. |
| 🔑 Depende de credencial | Funciona só com chave de API/conta configurada. |
| 🧪 Simulada | Não existe — proibido no produto final; usado apenas em testes automatizados. |
