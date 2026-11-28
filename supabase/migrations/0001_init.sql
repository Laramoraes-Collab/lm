-- Prompt Studio AI — esquema inicial (PostgreSQL / Supabase)
-- Convenções: todo registro tem owner_id (RLS), created_at/updated_at; textos de curso são imutáveis.

create extension if not exists vector;
create extension if not exists pg_trgm;
create extension if not exists unaccent;

-- ---------------------------------------------------------------- tipos
create type content_origin as enum (
  'original_curso',        -- texto exatamente como no material do curso
  'interpretacao_tecnica', -- leitura técnica do conteúdo (feita por IA ou pessoa), ainda não conferida
  'sugestao_ia',           -- criação da IA (ex.: versão otimizada)
  'autoral_usuaria',       -- escrito pela própria usuária
  'extracao_automatica'    -- metadado derivado por regra (ex.: lente 85mm detectada)
);
create type prompt_version_kind as enum ('original','otimizado','pt','en','negativo','corretivo','adaptado_provedor');
create type asset_role as enum (
  'ref_facial','ref_corporal','ref_cabelo','ref_maquiagem','ref_vestuario','ref_pose',
  'ref_cenario','ref_iluminacao','ref_composicao','ref_estilo','principal_edicao',
  'mascara','resultado','tratada','inspiracao','capa_prompt'
);
create type job_status as enum ('pendente','executando','concluido','erro','cancelado');
create type project_status as enum ('rascunho','em_andamento','em_revisao','concluido','arquivado');

-- ---------------------------------------------------------------- utilitário
create or replace function set_updated_at() returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end $$;

-- ---------------------------------------------------------------- perfil
create table profiles (
  id uuid primary key references auth.users on delete cascade,
  display_name text,
  preferences jsonb not null default '{}',   -- tema, idioma, provedor padrão
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------- fontes e ingestão
create table sources (                 -- curso / profissional / origem
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users on delete cascade,
  nome text not null,
  profissional text,                    -- null quando não identificável (não inventar)
  plataforma text,
  link text,
  status_extracao text,
  notas text,
  created_at timestamptz not null default now(),
  unique (owner_id, nome)
);

create table source_modules (           -- módulo, PDF, galeria, aula
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users on delete cascade,
  source_id uuid not null references sources on delete cascade,
  nome text not null,
  tipo text,                            -- pdf, docx, planilha, video, galeria, site
  link text,
  unique (source_id, nome)
);

create table ingestion_batches (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users on delete cascade,
  descricao text not null,
  arquivo_origem text,
  status job_status not null default 'pendente',
  totais jsonb not null default '{}',   -- novos, duplicados, variações, contradições
  created_at timestamptz not null default now(),
  finished_at timestamptz
);

-- ---------------------------------------------------------------- categorias e tags
create table categories (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users on delete cascade,
  parent_id uuid references categories on delete set null,  -- subcategorias
  nome text not null,
  ordem int not null default 0,
  unique (owner_id, parent_id, nome)
);

create table tags (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users on delete cascade,
  nome text not null,
  unique (owner_id, nome)
);

-- ---------------------------------------------------------------- prompts
create table prompts (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users on delete cascade,
  legacy_id text,                       -- ID da planilha (nunca muda)
  titulo text not null,
  objetivo text,
  category_id uuid references categories on delete set null,
  subcategory_id uuid references categories on delete set null,
  source_id uuid references sources on delete set null,
  module_id uuid references source_modules on delete set null,
  batch_id uuid references ingestion_batches on delete set null,
  cover_asset_id uuid,                  -- imagem de referência (FK adicionada após assets)
  ferramentas_recomendadas text[] not null default '{}',
  parametros jsonb not null default '{}',        -- lente, abertura, proporção… (+ origin por campo)
  dicas_aplicacao text,
  erros_comuns text,
  content_hash text not null,           -- hash do texto original normalizado
  dup_group text,                       -- agrupa duplicatas/variações
  dup_kind text check (dup_kind in ('exata','variacao','complementar','contraditoria')),
  favorito boolean not null default false,
  avaliacao smallint check (avaliacao between 1 and 5),
  uso_count int not null default 0,
  arquivado boolean not null default false,
  search_tsv tsvector,
  embedding vector(1536),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (owner_id, legacy_id)
);
create index prompts_category_idx on prompts (owner_id, category_id);
create index prompts_hash_idx on prompts (owner_id, content_hash);
create index prompts_tsv_idx on prompts using gin (search_tsv);
create index prompts_trgm_idx on prompts using gin (titulo gin_trgm_ops);
create index prompts_embedding_idx on prompts using hnsw (embedding vector_cosine_ops);
create trigger prompts_updated before update on prompts for each row execute function set_updated_at();

create table prompt_versions (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users on delete cascade,
  prompt_id uuid not null references prompts on delete cascade,
  kind prompt_version_kind not null,
  origin content_origin not null,
  idioma text check (idioma in ('pt','en','misto')),
  texto text not null,
  provider text,                        -- quando kind = adaptado_provedor
  derived_from uuid references prompt_versions,
  nota text,                            -- por que esta versão existe
  version_no int not null default 1,
  created_at timestamptz not null default now()
);
create index prompt_versions_prompt_idx on prompt_versions (prompt_id, kind, version_no desc);

-- O texto original do curso não pode ser alterado nem ter a origem trocada
create or replace function protect_original_version() returns trigger language plpgsql as $$
begin
  if old.kind = 'original' and (new.texto is distinct from old.texto or new.origin is distinct from old.origin
                                or new.kind is distinct from old.kind) then
    raise exception 'A versão original de um prompt é imutável. Crie uma nova versão.';
  end if;
  return new;
end $$;
create trigger prompt_versions_protect before update on prompt_versions
  for each row execute function protect_original_version();

create table prompt_tags (
  prompt_id uuid references prompts on delete cascade,
  tag_id uuid references tags on delete cascade,
  primary key (prompt_id, tag_id)
);

-- Atualiza o índice textual em português a partir do título, objetivo e versão original
create or replace function refresh_prompt_tsv(p uuid) returns void language sql as $$
  update prompts pr set search_tsv =
    setweight(to_tsvector('portuguese', unaccent(coalesce(pr.titulo,''))), 'A') ||
    setweight(to_tsvector('portuguese', unaccent(coalesce(pr.objetivo,''))), 'B') ||
    setweight(to_tsvector('portuguese', unaccent(coalesce(
      (select string_agg(v.texto, ' ') from prompt_versions v where v.prompt_id = pr.id and v.kind in ('original','pt')), ''))), 'C')
  where pr.id = p;
$$;

-- ---------------------------------------------------------------- conhecimento (dicas e técnicas)
create table knowledge_items (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users on delete cascade,
  source_id uuid references sources on delete set null,
  module_id uuid references source_modules on delete set null,
  localizacao text,                     -- página, minuto da aula, slide
  assunto text not null,                -- iluminação, pose, identidade, ferramenta…
  ferramenta text,                      -- gemini, openai, midjourney… (quando específica)
  conteudo text not null,
  aplicacao_pratica text,
  origin content_origin not null,
  conferido boolean not null default false,
  relacao text check (relacao in ('novo','duplicado','complementar','contraditorio')),
  relacionado_a uuid references knowledge_items,
  embedding vector(1536),
  created_at timestamptz not null default now()
);
create index knowledge_embedding_idx on knowledge_items using hnsw (embedding vector_cosine_ops);

-- ---------------------------------------------------------------- projetos, consentimento e arquivos
create table projects (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users on delete cascade,
  folder text,                          -- organização por pastas
  nome text not null,
  cliente text,
  objetivo text,
  briefing text,
  identidade_visual jsonb not null default '{}',   -- paleta, fontes, tom
  status project_status not null default 'rascunho',
  observacoes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger projects_updated before update on projects for each row execute function set_updated_at();

create table consents (                 -- LGPD: autorização de uso da imagem da pessoa retratada
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users on delete cascade,
  project_id uuid references projects on delete cascade,
  pessoa text not null,
  finalidade text not null,
  autoriza_ia_generativa boolean not null default false,
  documento_path text,                  -- termo assinado (storage)
  valido_ate date,
  revogado_em timestamptz,
  created_at timestamptz not null default now()
);

create table assets (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users on delete cascade,
  project_id uuid references projects on delete cascade,
  consent_id uuid references consents on delete set null,
  parent_asset_id uuid references assets on delete set null,  -- original preservado
  storage_path text not null,
  role asset_role not null,
  mime text not null,
  width int, height int, bytes bigint,
  sha256 text,
  status_curadoria text check (status_curadoria in ('aprovada','descartada','em_avaliacao')),
  ordem int not null default 0,
  descricao text,
  created_at timestamptz not null default now()
);
create index assets_project_idx on assets (project_id, role);
alter table prompts add constraint prompts_cover_fk foreign key (cover_asset_id) references assets on delete set null;

-- ---------------------------------------------------------------- acervo de referências visuais
create table visual_refs (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users on delete cascade,
  asset_id uuid not null references assets on delete cascade,
  tipo text not null,                   -- pose, vestuario, cenario, iluminacao, maquiagem, penteado, composicao, paleta, estilo, editorial, inspiracao
  titulo text,
  notas text,
  paleta text[],                        -- cores hex extraídas
  embedding vector(1536),
  created_at timestamptz not null default now()
);
create table collections (              -- moodboards, coleções e pastas
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users on delete cascade,
  parent_id uuid references collections on delete cascade,
  project_id uuid references projects on delete set null,
  tipo text not null check (tipo in ('moodboard','colecao','pasta')),
  nome text not null,
  layout jsonb not null default '{}',
  created_at timestamptz not null default now()
);
create table collection_items (
  collection_id uuid references collections on delete cascade,
  visual_ref_id uuid references visual_refs on delete cascade,
  posicao int not null default 0,
  primary key (collection_id, visual_ref_id)
);
create table prompt_visual_refs (
  prompt_id uuid references prompts on delete cascade,
  visual_ref_id uuid references visual_refs on delete cascade,
  primary key (prompt_id, visual_ref_id)
);

-- ---------------------------------------------------------------- gerações
create table provider_pricing (         -- tabela de preços versionada (estimativas)
  id uuid primary key default gen_random_uuid(),
  provider text not null,
  model text not null,
  unidade text not null,                -- imagem_1k, imagem_2k, 1M_tokens_entrada…
  preco_usd numeric(10,5) not null,
  vigente_desde date not null,
  fonte_url text
);

create table generations (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users on delete cascade,
  project_id uuid references projects on delete set null,
  prompt_id uuid references prompts on delete set null,
  prompt_version_id uuid references prompt_versions on delete set null,
  comparison_group uuid,                -- mesma proposta em 2+ provedores
  retry_of uuid references generations,
  provider text not null,
  model text not null,
  modo text not null check (modo in ('texto_para_imagem','edicao','edicao_mascara','manual')),
  prompt_enviado text not null,         -- exatamente o que foi para a API
  parametros jsonb not null default '{}',
  identidade jsonb not null default '{}',  -- regras de preservação ativas
  status job_status not null default 'pendente',
  erro text,
  custo_estimado_usd numeric(10,4),
  custo_real_usd numeric(10,4),
  duracao_ms int,
  provider_request_id text,
  created_at timestamptz not null default now(),
  finished_at timestamptz
);
create index generations_project_idx on generations (owner_id, project_id, created_at desc);

create table generation_inputs (
  generation_id uuid references generations on delete cascade,
  asset_id uuid references assets on delete cascade,
  role asset_role not null,
  posicao int not null,                 -- ordem enviada à API ("Imagem 1, 2…")
  primary key (generation_id, asset_id)
);
create table generation_outputs (
  generation_id uuid references generations on delete cascade,
  asset_id uuid references assets on delete cascade,
  primary key (generation_id, asset_id)
);

-- ---------------------------------------------------------------- laboratório e qualidade
create table enhancements (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users on delete cascade,
  input_asset_id uuid not null references assets on delete cascade,
  output_asset_id uuid references assets on delete set null,
  operacao text not null,               -- upscale_2x, denoise, remover_fundo, converter_webp…
  metodo text not null check (metodo in ('interpolacao','conservador','generativo')),
  autorizado_generativo boolean not null default false,
  engine text not null,                 -- sharp-lanczos3, real-esrgan, …
  parametros jsonb not null default '{}',
  res_original text, res_final text,
  status job_status not null default 'pendente',
  erro text,
  custo_usd numeric(10,4),
  created_at timestamptz not null default now(),
  check (metodo <> 'generativo' or autorizado_generativo)
);

create table qc_reviews (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users on delete cascade,
  asset_id uuid not null references assets on delete cascade,
  generation_id uuid references generations on delete set null,
  avaliador text not null check (avaliador in ('manual','ia')),
  checklist jsonb not null,             -- {anatomia: {nota, obs}, maos: {...}, olhos: {...}, ...}
  nota_geral smallint check (nota_geral between 1 and 5),
  prompt_corretivo text,
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------- auditoria, custos e tarefas
create table activity_log (
  id bigint generated always as identity primary key,
  owner_id uuid not null default auth.uid() references auth.users on delete cascade,
  entidade text not null, entidade_id uuid, acao text not null,
  detalhes jsonb not null default '{}',
  created_at timestamptz not null default now()
);
create table provider_usage (
  id bigint generated always as identity primary key,
  owner_id uuid not null default auth.uid() references auth.users on delete cascade,
  provider text not null, model text not null,
  generation_id uuid references generations on delete set null,
  tokens_in int, tokens_out int, imagens int,
  custo_usd numeric(10,4),
  created_at timestamptz not null default now()
);
create table jobs (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users on delete cascade,
  tipo text not null, payload jsonb not null,
  status job_status not null default 'pendente',
  tentativas int not null default 0, erro text,
  run_after timestamptz not null default now(),
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------- busca semântica híbrida
create or replace function search_prompts(q text, q_embedding vector(1536), lim int default 30)
returns table (id uuid, titulo text, score real) language sql stable as $$
  with sem as (
    select p.id, 1 - (p.embedding <=> q_embedding) as s
    from prompts p where p.owner_id = auth.uid() and p.embedding is not null and not p.arquivado
    order by p.embedding <=> q_embedding limit 100
  ), txt as (
    select p.id, ts_rank(p.search_tsv, websearch_to_tsquery('portuguese', unaccent(q))) as s
    from prompts p where p.owner_id = auth.uid() and p.search_tsv @@ websearch_to_tsquery('portuguese', unaccent(q))
    limit 100
  )
  select p.id, p.titulo, (coalesce(sem.s,0) * 0.7 + coalesce(least(txt.s,1),0) * 0.3)::real as score
  from prompts p
  left join sem on sem.id = p.id left join txt on txt.id = p.id
  where sem.id is not null or txt.id is not null
  order by score desc limit lim;
$$;

-- ---------------------------------------------------------------- RLS
do $$
declare t text;
begin
  foreach t in array array['sources','source_modules','ingestion_batches','categories','tags','prompts',
    'prompt_versions','knowledge_items','projects','consents','assets','visual_refs','collections',
    'generations','enhancements','qc_reviews','activity_log','provider_usage','jobs']
  loop
    execute format('alter table %I enable row level security', t);
    execute format('create policy %I on %I for all using (owner_id = auth.uid()) with check (owner_id = auth.uid())',
                   t || '_owner', t);
  end loop;
end $$;

alter table profiles enable row level security;
create policy profiles_self on profiles for all using (id = auth.uid()) with check (id = auth.uid());

-- Tabelas de junção: acesso via registro pai
alter table prompt_tags enable row level security;
create policy prompt_tags_owner on prompt_tags for all
  using (exists (select 1 from prompts p where p.id = prompt_id and p.owner_id = auth.uid()))
  with check (exists (select 1 from prompts p where p.id = prompt_id and p.owner_id = auth.uid()));
alter table collection_items enable row level security;
create policy collection_items_owner on collection_items for all
  using (exists (select 1 from collections c where c.id = collection_id and c.owner_id = auth.uid()))
  with check (exists (select 1 from collections c where c.id = collection_id and c.owner_id = auth.uid()));
alter table prompt_visual_refs enable row level security;
create policy prompt_visual_refs_owner on prompt_visual_refs for all
  using (exists (select 1 from prompts p where p.id = prompt_id and p.owner_id = auth.uid()))
  with check (exists (select 1 from prompts p where p.id = prompt_id and p.owner_id = auth.uid()));
alter table generation_inputs enable row level security;
create policy generation_inputs_owner on generation_inputs for all
  using (exists (select 1 from generations g where g.id = generation_id and g.owner_id = auth.uid()))
  with check (exists (select 1 from generations g where g.id = generation_id and g.owner_id = auth.uid()));
alter table generation_outputs enable row level security;
create policy generation_outputs_owner on generation_outputs for all
  using (exists (select 1 from generations g where g.id = generation_id and g.owner_id = auth.uid()))
  with check (exists (select 1 from generations g where g.id = generation_id and g.owner_id = auth.uid()));
alter table provider_pricing enable row level security;
create policy provider_pricing_read on provider_pricing for select using (auth.role() = 'authenticated');
