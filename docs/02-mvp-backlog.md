# Prompt Studio AI — MVP, backlog e critérios de aceitação

Versão 0.1 · 28/11/2026

## 1. Mapa de funcionalidades × fases

| Módulo | MVP (Fase 1) | Fase 2 | Fase 3 |
|---|---|---|---|
| 3. Ingestão | Importar planilha-índice e novos CSV/XLSX no padrão de 9 colunas; agrupar duplicatas; relatório do lote | PDF/DOCX/Google Docs com extração assistida por IA e fila de revisão; detecção de contradições | OCR de capturas, transcrição de vídeo/áudio |
| 4. Dashboard | Totais (prompts, cursos, categorias, projetos, gerações, favoritos), últimas criações, atividades, busca, atalhos | Dicas personalizadas por uso | Painel de custos por mês/projeto |
| 5. Biblioteca | CRUD, duplicar, favoritar, avaliar, tags, categorias editáveis, filtros, copiar, "usar no estúdio", histórico de versões, busca híbrida (texto + semântica) | Versão otimizada, PT/EN e negativo geradas por IA (marcadas `sugestao_ia`); triagem dos 362 "Diversos" | Imagem de referência gerada automaticamente |
| 6. Estúdio | Múltiplos uploads com papel por imagem, reordenar/substituir/excluir/prévia, edição do prompt em tempo real, montagem automática do mapa de imagens | Sugestão automática do papel de cada imagem (visão) | — |
| 7. Construtor | Modo rápido e profissional (identidade, direção, técnica) com montagem automática e validação de conflitos por regras | Modo avançado completo; recomendações a partir do acervo | Presets salvos por cliente |
| 8. Integração IA | OpenAI Images + Gemini Nano Banana; registro de prompt/modelo/custo; erros e nova tentativa; comparação lado a lado; fluxo manual "copiar + abrir" | Novos provedores via adaptador | — |
| 9. Identidade | Bloco configurável de preservação; edição localizada com máscara (OpenAI) e por instrução (Gemini) | Editor de máscara com pincel | — |
| 10. Laboratório | Interpolação 2x/4x (sharp), conversão PNG/JPEG/WebP, compressão, contraste/cor/nitidez, antes/depois com controle deslizante, zoom, original preservado | Upscale generativo e restauração (API externa, com autorização), remoção de fundo, redução de ruído | 8x, correção de desfoque |
| 11. Mentoria | — | Assistente com RAG na base (cita a fonte de cada dica); Dicas das Especialistas | Análise de fotos de referência |
| 12. Referências | Upload, tipo, tags, vínculo com prompts | Moodboards e coleções | Extração automática de paleta |
| 13. Projetos | Projeto com briefing, fotos autorizadas (consentimento), gerações, aprovadas/descartadas, status, exportar ZIP | Pastas, identidade visual, histórico detalhado | — |
| 14. Engenharia reversa | — | Análise da imagem inspiracional + prompt reutilizável com parâmetros marcados como "estimativa" | — |
| 15. Qualidade | Checklist manual + prompt corretivo montado a partir dos itens reprovados | Análise assistida por IA (visão) | — |
| 17. Segurança | Auth, RLS, storage privado, chaves no servidor, exportação e exclusão de dados, registro de custos | Chave própria da usuária cifrada, backup automático | — |

**Justificativa do recorte do MVP:** entrega o ciclo completo *encontrar prompt → anexar fotos → gerar em 1 ou 2 provedores → avaliar → tratar → guardar no projeto* com o acervo real já carregado. Mentoria e engenharia reversa dependem de uma base de conhecimento curada (dicas), que só fica consistente depois que os materiais textuais dos cursos forem enviados — por isso entram na Fase 2.

## 2. Backlog priorizado (épicos → histórias)

Estimativa em pontos (1 = poucas horas, 8 = vários dias). Estado conforme legenda de `01-arquitetura.md`.

### E0 — Fundação
| # | História | Pts | Estado |
|---|---|---|---|
| 0.1 | Análise do acervo real (3.242 prompts, 5 fontes, 51 modalidades) | 2 | ✅ |
| 0.2 | Arquitetura, esquema do banco, fluxos, custos e backlog | 3 | ✅ |
| 0.3 | Esquema PostgreSQL com RLS, versões imutáveis e busca híbrida (validado em Postgres 16 + pgvector) | 3 | ✅ |
| 0.4 | Importador da planilha com mapeamento de categorias, duplicatas e extração de parâmetros | 3 | ✅ |
| 0.5 | Projeto Next.js + Tailwind + tema (claro/escuro, paleta) + layout responsivo com menu retrátil | 5 | ⏳ |
| 0.6 | Supabase: projeto, Auth, buckets privados, aplicar migração | 2 | ⏳ 🔑 |
| 0.7 | Carga do acervo no banco (importador → Supabase) + geração de embeddings | 3 | ⏳ 🔑 |

### E1 — Biblioteca e Dashboard
| # | História | Pts | Estado |
|---|---|---|---|
| 1.1 | Lista com filtros (categoria, fonte, tags, favoritos, ferramenta, proporção) e paginação | 5 | ⏳ |
| 1.2 | Página do prompt: original (imutável), versões, parâmetros, fonte/módulo/link, selos de origem | 5 | ⏳ |
| 1.3 | Criar, editar (nova versão), duplicar, arquivar, favoritar, avaliar, tags, copiar | 5 | ⏳ |
| 1.4 | Categorias e subcategorias editáveis | 2 | ⏳ |
| 1.5 | Busca híbrida (texto em português + semântica) | 3 | ⏳ 🔑 |
| 1.6 | Dashboard com indicadores reais e atividades | 3 | ⏳ |

### E2 — Estúdio, Construtor e Identidade
| # | História | Pts | Estado |
|---|---|---|---|
| 2.1 | Upload múltiplo com papel por imagem, reordenar, substituir, excluir, prévia; remoção de EXIF | 5 | ⏳ |
| 2.2 | Editor de prompt em tempo real com mapa de imagens montado automaticamente | 3 | ⏳ |
| 2.3 | Bloco de preservação de identidade configurável (9 regras) | 2 | ⏳ |
| 2.4 | Construtor modos rápido/profissional + validador de conflitos (regras) | 8 | ⏳ |
| 2.5 | Edição localizada: seleção do elemento a alterar; máscara quando o provedor suporta | 5 | ⏳ |

### E3 — Integração IA
| # | História | Pts | Estado |
|---|---|---|---|
| 3.1 | Camada de provedores (interface, capacidades, tabela de preços) | 3 | ⏳ |
| 3.2 | Adaptador OpenAI Images (gerar, editar, máscara) | 3 | ⏳ 🔑 |
| 3.3 | Adaptador Gemini Nano Banana (gerar, editar com referências) | 3 | ⏳ 🔑 |
| 3.4 | Execução assíncrona, erros legíveis, nova tentativa, registro de custo | 3 | ⏳ |
| 3.5 | Comparação lado a lado | 3 | ⏳ 🔑 |
| 3.6 | Fluxo manual (copiar prompt adaptado + abrir ferramenta + enviar resultado) | 1 | ⏳ |

### E4 — Qualidade, Laboratório e Projetos
| # | História | Pts | Estado |
|---|---|---|---|
| 4.1 | Checklist manual (13 critérios) + prompt corretivo | 3 | ⏳ |
| 4.2 | Laboratório: interpolação, conversão, compressão, ajustes; antes/depois; zoom; tela cheia; original preservado | 5 | ⏳ |
| 4.3 | Projetos: briefing, consentimento, fotos, gerações, aprovadas/descartadas, status, exportação ZIP | 5 | ⏳ |
| 4.4 | Referências visuais básicas vinculadas a prompts | 3 | ⏳ |
| 4.5 | Exportação completa do acervo e exclusão de dados (LGPD) | 3 | ⏳ |

**Total MVP restante:** ~95 pontos (≈ 4 a 6 semanas de desenvolvimento contínuo).

### Fase 2 (resumo)
Ingestão de PDF/DOCX com revisão · versões otimizadas/PT/EN/negativo por IA · triagem automática de categorias · Mentoria com RAG e citação de fonte · Dicas das Especialistas · Engenharia reversa · QC assistido por IA · Upscale generativo/restauração/remoção de fundo · Moodboards · Editor de máscara.

## 3. Critérios de aceitação (MVP)

**Ingestão**
- Importar a planilha atual cria exatamente 3.242 prompts, 5 fontes e 106 módulos; nenhum registro é descartado.
- Reimportar o mesmo arquivo não cria duplicatas (idempotência por `legacy_id` + `content_hash`).
- Duplicatas exatas e variações aparecem agrupadas, com indicação visual, e podem ser desagrupadas.
- O texto original exibido é idêntico, caractere a caractere, ao da planilha.

**Biblioteca**
- Toda informação exibe selo de origem (Original do curso / Interpretação técnica / Sugestão da IA / Minha autoria).
- Editar um prompt nunca altera a versão original; cria versão numerada com data.
- A busca "dentista sorrindo em consultório claro" retorna prompts relevantes mesmo sem essas palavras no título (resposta < 1,5 s).
- Copiar coloca na área de transferência exatamente a versão selecionada.

**Estúdio e geração**
- É possível anexar até o limite do provedor escolhido; o app avisa antes de gerar se o limite for excedido.
- O prompt enviado inclui o mapa "Imagem N = papel", na ordem real de envio, e fica registrado na geração.
- Se a chave do provedor não estiver configurada, o botão de geração mostra "Configurar chave" e oferece o fluxo manual — nunca um resultado falso.
- Erros da API são exibidos em português, com opção de tentar novamente; a nova tentativa fica ligada à original.
- Comparação: duas gerações em paralelo, exibidas lado a lado com modelo, tempo e custo estimado.
- O app não afirma fidelidade facial garantida; o bloco de identidade é apresentado como "instruções de preservação".

**Construtor**
- Selecionar opções gera texto coerente em português e inglês.
- O validador sinaliza, por exemplo: "f/1.4" com "tudo nítido do primeiro ao último plano"; "luz dura de meio-dia" com "golden hour"; "8K" repetido; "pele sem poros" com "textura natural da pele".

**Laboratório**
- Interpolação 2x/4x informa resolução original e final e rotula o método ("interpolação — não cria detalhes").
- Modo generativo só executa após confirmação explícita, registrada.
- O arquivo original nunca é sobrescrito; exportação em PNG, JPEG e WebP funciona.

**Segurança**
- Nenhuma chave de API aparece no código enviado ao navegador (verificado no build).
- Uma usuária não consegue ler registros de outra (testes de RLS).
- Excluir um projeto remove também seus arquivos do storage.

## 4. Riscos e decisões pendentes

| Risco / decisão | Impacto | Encaminhamento |
|---|---|---|
| Preços e modelos de IA mudam com frequência | Custo estimado incorreto | Tabela `provider_pricing` editável, com data de vigência e link da fonte |
| Fidelidade facial varia por modelo | Expectativa frustrada | Comparação lado a lado + checklist de fidelidade; nunca prometer 100% |
| Direitos autorais dos cursos | Jurídico | Acervo apenas de uso pessoal; textos fora do repositório; sem compartilhamento público |
| Fotos de clientes (LGPD) | Jurídico/reputação | Consentimento por projeto, storage privado, exclusão definitiva |
| "Dentista – FEED PRONTO" sem conteúdo liberado | Lacuna em ensaios odontológicos | Aguardar liberação pela vendedora |
| Categorias "Ensaios médicos/odontológicos/engenharia" ainda sem prompts dedicados | Biblioteca incompleta | Prompts de Profissões (Fisioterapeuta, Advogada…) estão em "Ensaios profissionais"; reclassificar por subcategoria na triagem |
