#!/usr/bin/env python3
"""
Importador do acervo de prompts — Prompt Studio AI.

Lê a planilha "Prompts IA — Índice organizado" exportada em CSV (9 colunas:
ID, Título, Modalidade, Objetivo, Prompt, Curso/Fonte, PDF/Página, Link, Observações)
e produz:

  data/acervo/prompts.jsonl   -> um registro normalizado por prompt (NÃO versionado no git)
  data/acervo/sources.json    -> fontes/cursos e módulos identificados (NÃO versionado)
  docs/relatorio-importacao.md -> estatísticas agregadas, sem texto dos prompts (versionado)

Regras aplicadas (ver docs/01-arquitetura.md, seção "Ingestão"):
  * O texto original do prompt é preservado byte a byte em `original_text`.
  * Tudo o que o script deriva automaticamente fica em `extracted`, com
    origin = "extracao_automatica" — nunca é atribuído às autoras dos cursos.
  * Nenhum registro é descartado: duplicatas são apenas agrupadas (dup_group).
  * O script é idempotente: o mesmo CSV gera o mesmo resultado (hash estável).

Uso:
  python3 scripts/import_acervo.py caminho/para/indice.csv
"""
from __future__ import annotations

import csv
import hashlib
import json
import re
import sys
import unicodedata
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "data" / "acervo"
REPORT = ROOT / "docs" / "relatorio-importacao.md"

# --------------------------------------------------------------------------
# Mapeamento Modalidade (planilha) -> Categoria da Biblioteca.
# A modalidade original é preservada como subcategoria; nada se perde.
# Categorias marcadas (+) não estavam na lista inicial e foram criadas porque
# o acervo real as exige (o requisito permite adicionar novas categorias).
# --------------------------------------------------------------------------
CATEGORY_MAP = {
    "Foto IA - Retrato": "Retratos femininos",
    "Foto IA - Perfil/Close-up": "Retratos femininos",
    "Foto IA - Masculino": "Retratos masculinos",
    "Foto IA - Infantil": "Retratos infantis",
    "Foto IA - Corporativo": "Retratos corporativos",
    "Foto IA - Corporativo/LinkedIn": "Retratos corporativos",
    "Foto IA - Reuniões/Corporativo": "Retratos corporativos",
    "Foto IA - Escritório": "Retratos corporativos",
    "Foto IA - Home office": "Retratos corporativos",
    "Foto IA - Empresária": "Personal branding",
    "Foto IA - Empreendedora": "Personal branding",
    "Foto IA - Criadora de conteúdo": "Personal branding",
    "Foto IA - Influencers": "Personal branding",
    "Foto IA - Instagram/Trends": "Marketing digital",
    "Foto IA - Profissões": "Ensaios profissionais",
    "Foto IA - Estúdio": "Ensaios profissionais",
    "Foto IA - Estúdio Premium": "Beauty editorial",
    "Foto IA - Editorial": "Fashion editorial",
    "Foto IA - Editorial P&B": "Fashion editorial",
    "Foto IA - Fashion mood": "Fashion editorial",
    "Foto IA - Dia a dia fashion": "Street style",
    "Foto IA - Jeans": "Street style",
    "Foto IA - Paparazzi": "Street style",
    "Foto IA - Night out": "Street style",
    "Foto IA - Paris": "Street style",
    "Foto IA - Cafeteria": "Street style",
    "Foto IA - Pôr do sol": "Fotografia cinematográfica",
    "Foto IA - Família": "Ensaios familiares",
    "Foto IA - Gestante": "Ensaios familiares",
    "Foto IA - Pet": "Ensaios familiares",
    "Foto IA - Casal": "Ensaios de casal",
    "Foto IA - Pré-wedding/Noiva": "Ensaios de casal",
    "Foto IA - Aniversário": "Datas comemorativas",
    "Foto IA - Natal": "Datas comemorativas",
    "Foto IA - Réveillon": "Datas comemorativas",
    "Foto IA - Halloween": "Datas comemorativas",
    "Foto IA - Arraiá/Caipira": "Datas comemorativas",
    "Foto IA - Agro/Rodeio": "Ensaios temáticos",
    "Foto IA - Country": "Ensaios temáticos",
    "Foto IA - Boho": "Ensaios temáticos",
    "Foto IA - Flores": "Ensaios temáticos",
    "Foto IA - Sensual": "Ensaios temáticos",
    "Foto IA - Gratidão": "Ensaios temáticos",
    "Foto IA - Outono-Inverno": "Ensaios temáticos",
    "Foto IA - Verão/Praia": "Ensaios temáticos",
    "Foto IA - Natureza": "Ensaios temáticos",
    "Foto IA - Edição de foto": "Edição localizada",
    "Foto IA - Lifestyle": "Lifestyle (+)",
    "Foto IA - Em casa": "Lifestyle (+)",
    "Foto IA - Fitness": "Fitness (+)",
    "Foto IA - Diversos": "Diversos — triagem pendente (+)",
}
FALLBACK_CATEGORY = "Diversos — triagem pendente (+)"

# Ferramentas citadas explicitamente no texto do prompt
TOOL_PATTERNS = {
    "gemini": r"\bgemini\b|nano ?banana",
    "openai": r"chat ?gpt|\bgpt[- ]?\d|openai|dall[- ·]?e|sora",
    "midjourney": r"midjourney|--ar\b|--v\s?\d",
    "leonardo": r"leonardo",
    "flux": r"\bflux\b",
}

RE_ASPECT = re.compile(r"\b(1:1|2:3|3:2|3:4|4:3|4:5|5:4|9:16|16:9|21:9)\b")
RE_LENS = re.compile(r"\b(\d{2,3})\s?mm\b")
RE_APERTURE = re.compile(r"\bf\s?/\s?(\d{1,2}(?:[.,]\d)?)")
RE_ISO = re.compile(r"\biso\s?(\d{2,5})\b")
RE_KELVIN = re.compile(r"\b(\d{4})\s?k\b")
RE_RES = re.compile(r"\b(8k|4k|2k|full ?hd)\b")
RE_IDENTITY = re.compile(
    r"identidade|mesma pessoa|same person|rosto[^.]{0,40}(idêntic|exat|original|preserv)"
    r"|preserv\w*[^.]{0,30}(rosto|traços|feições)|imagem de referência|foto (carregada|enviada|anexada)"
)
RE_NEGATIVE_HINT = re.compile(r"\b(sem|evitar|evite|não|nunca|zero|no|avoid|without)\b")
EN_WORDS = re.compile(r"\b(the|with|and|wearing|while|her|his|soft|light)\b")
PT_WORDS = re.compile(r"\b(com|uma|sem|para|olhar|luz|cabelo|mulher|fundo)\b")


def normalize(text: str) -> str:
    t = unicodedata.normalize("NFKD", text.lower())
    t = "".join(ch for ch in t if not unicodedata.combining(ch))
    t = re.sub(r"[^a-z0-9: ]+", " ", t)
    return re.sub(r"\s+", " ", t).strip()


def sha(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def parse_source(fonte: str) -> dict:
    """Separa curso / profissional / plataforma sem inventar dados."""
    plat = None
    m = re.search(r"\(([^)]+)\)\s*$", fonte)
    if m:
        plat = m.group(1)
    profissional = None
    for pat in (r"com (Michela)", r"-\s*(Jaquelina Alves)", r"(Oliveira Prompts)", r"@(jaquelinaalves)"):
        mm = re.search(pat, fonte, re.I)
        if mm:
            profissional = mm.group(1)
    return {
        "nome": fonte.strip(),
        "plataforma": plat,
        "profissional": profissional,  # None quando não identificável -> não inventar
        "slug": normalize(fonte).replace(" ", "-")[:80],
    }


def detect_language(low: str) -> str:
    en, pt = len(EN_WORDS.findall(low)), len(PT_WORDS.findall(low))
    if en > pt * 1.5:
        return "en"
    if pt > en * 1.5:
        return "pt"
    return "misto"


def extract(prompt: str) -> dict:
    low = prompt.lower()
    tools = [k for k, p in TOOL_PATTERNS.items() if re.search(p, low)]
    return {
        "origin": "extracao_automatica",
        "aspect_ratios": sorted(set(RE_ASPECT.findall(low))),
        "lentes_mm": sorted({int(x) for x in RE_LENS.findall(low)}),
        "aberturas": sorted({x.replace(",", ".") for x in RE_APERTURE.findall(low)}),
        "iso": sorted({int(x) for x in RE_ISO.findall(low)}),
        "temperatura_k": sorted({int(x) for x in RE_KELVIN.findall(low) if 1800 <= int(x) <= 10000}),
        "resolucao_citada": sorted(set(RE_RES.findall(low))),
        "ferramentas_citadas": tools,
        "preservacao_identidade": bool(RE_IDENTITY.search(low)),
        "contem_restricoes": bool(RE_NEGATIVE_HINT.search(low)),
        "idioma": detect_language(low),
        "tamanho_caracteres": len(prompt),
    }


def word_set(norm: str) -> set[str]:
    return set(norm.split())


def jaccard(a: set, b: set) -> float:
    return len(a & b) / len(a | b) if a and b else 0.0


def main(csv_path: str) -> None:
    rows = list(csv.reader(open(csv_path, encoding="utf-8-sig")))
    header, data = rows[0], rows[1:]
    expected = ["ID", "Título", "Modalidade", "Objetivo"]
    if header[:4] != expected:
        sys.exit(f"Cabeçalho inesperado: {header[:4]} (esperado {expected})")

    sources: dict[str, dict] = {}
    modules: Counter = Counter()
    records = []
    for r in data:
        r = (r + [""] * 9)[:9]
        pid, titulo, modalidade, objetivo, prompt, fonte, pdf_pag, link, obs = (c.strip() for c in r)
        src = sources.setdefault(fonte, parse_source(fonte))
        modules[(fonte, pdf_pag)] += 1
        norm = normalize(prompt)
        records.append({
            "legacy_id": pid,
            "titulo": titulo,
            "modalidade_original": modalidade,
            "categoria": CATEGORY_MAP.get(modalidade, FALLBACK_CATEGORY),
            "subcategoria": modalidade.replace("Foto IA - ", ""),
            "objetivo": objetivo,
            "original_text": r[4],  # preservado sem trim
            "original_origin": "original_curso",
            "fonte": {"curso": src["nome"], "slug": src["slug"], "modulo": pdf_pag or None, "link": link or None},
            "observacoes_planilha": obs or None,
            "content_hash": sha(norm),
            "extracted": extract(prompt),
        })

    # ---------------- duplicatas exatas (texto normalizado) ----------------
    by_hash = defaultdict(list)
    for rec in records:
        by_hash[rec["content_hash"]].append(rec)
    exact_groups = [g for g in by_hash.values() if len(g) > 1]
    for i, g in enumerate(exact_groups, 1):
        for rec in g:
            rec["dup_group"] = f"E{i:04d}"
            rec["dup_kind"] = "exata"

    # ---------------- quase-duplicatas (variações) ----------------
    # Bucket pelo início do texto para evitar O(n²) global; Jaccard de palavras >= 0.85
    buckets = defaultdict(list)
    for rec in records:
        if "dup_group" in rec:
            continue
        key = normalize(rec["original_text"])[:60]
        buckets[key].append(rec)
    near = 0
    for key, recs in buckets.items():
        if len(recs) < 2:
            continue
        sets = [word_set(normalize(x["original_text"])) for x in recs]
        gid = None
        for i in range(1, len(recs)):
            if jaccard(sets[0], sets[i]) >= 0.85:
                gid = gid or f"N{near + 1:04d}"
                recs[0]["dup_group"] = gid
                recs[0]["dup_kind"] = "variacao"
                recs[i]["dup_group"] = gid
                recs[i]["dup_kind"] = "variacao"
        if gid:
            near += 1

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    with open(OUT_DIR / "prompts.jsonl", "w", encoding="utf-8") as f:
        for rec in records:
            f.write(json.dumps(rec, ensure_ascii=False) + "\n")
    srcs = [
        {**s, "modulos": sorted({m for (fo, m) in modules if fo == s["nome"] and m})}
        for s in sources.values()
    ]
    (OUT_DIR / "sources.json").write_text(json.dumps(srcs, ensure_ascii=False, indent=2), encoding="utf-8")

    write_report(records, sources, modules, exact_groups, near)
    print(f"{len(records)} prompts -> {OUT_DIR / 'prompts.jsonl'}")
    print(f"Relatório -> {REPORT}")


def write_report(records, sources, modules, exact_groups, near_groups) -> None:
    n = len(records)
    cat = Counter(r["categoria"] for r in records)
    mod = Counter(r["modalidade_original"] for r in records)
    src = Counter(r["fonte"]["curso"] for r in records)
    ex = [r["extracted"] for r in records]

    def pct(k: int) -> str:
        return f"{k} ({k / n:.0%})"

    def top(counter: Counter, k=8) -> str:
        return ", ".join(f"{a} ({b})" for a, b in counter.most_common(k))

    aspect = Counter(a for e in ex for a in e["aspect_ratios"])
    lens = Counter(l for e in ex for l in e["lentes_mm"])
    aper = Counter(a for e in ex for a in e["aberturas"])
    tools = Counter(t for e in ex for t in e["ferramentas_citadas"])
    lang = Counter(e["idioma"] for e in ex)
    sizes = sorted(e["tamanho_caracteres"] for e in ex)
    unmapped = sorted({r["modalidade_original"] for r in records if r["modalidade_original"] not in CATEGORY_MAP})
    in_exact = sum(len(g) for g in exact_groups)
    in_near = sum(1 for r in records if r.get("dup_kind") == "variacao")

    L = [
        "# Relatório de importação do acervo",
        "",
        "> Gerado automaticamente por `scripts/import_acervo.py`. Contém apenas estatísticas;",
        "> o texto dos prompts (material protegido por direitos autorais dos cursos) não é versionado.",
        "",
        "## Totais",
        f"- Prompts importados: **{n}** (nenhum descartado)",
        f"- Fontes/cursos: **{len(sources)}** · Módulos/arquivos de origem: **{len(modules)}**",
        f"- Modalidades distintas na planilha: **{len(mod)}** → mapeadas para **{len(cat)}** categorias",
        f"- Tamanho do prompt (caracteres): mín. {sizes[0]} · mediana {sizes[n // 2]} · máx. {sizes[-1]}",
        "",
        "## Por fonte",
        *[f"- {a}: {b}" for a, b in src.most_common()],
        "",
        "## Por categoria da Biblioteca",
        *[f"- {a}: {b}" for a, b in cat.most_common()],
        "",
        "## Duplicidade (os registros são mantidos e apenas agrupados)",
        f"- Duplicatas exatas (texto normalizado idêntico): {len(exact_groups)} grupos, {in_exact} registros",
        f"- Variações muito próximas (Jaccard ≥ 0,85): {near_groups} grupos, {in_near} registros",
        "",
        "## Características técnicas detectadas (extração automática — não atribuída às autoras)",
        f"- Pedem preservação de identidade / usam foto de referência: {pct(sum(e['preservacao_identidade'] for e in ex))}",
        f"- Contêm restrições (\"sem…\", \"evitar…\") que podem virar prompt negativo: {pct(sum(e['contem_restricoes'] for e in ex))}",
        f"- Citam proporção de imagem: {pct(sum(bool(e['aspect_ratios']) for e in ex))} — {top(aspect)}",
        f"- Citam distância focal: {pct(sum(bool(e['lentes_mm']) for e in ex))} — {top(Counter({f'{k}mm': v for k, v in lens.items()}))}",
        f"- Citam abertura: {pct(sum(bool(e['aberturas']) for e in ex))} — {top(Counter({f'f/{k}': v for k, v in aper.items()}))}",
        f"- Citam ISO: {pct(sum(bool(e['iso']) for e in ex))}",
        f"- Citam resolução (8K/4K): {pct(sum(bool(e['resolucao_citada']) for e in ex))}",
        f"- Citam ferramenta específica: {top(tools) or 'nenhuma'}",
        f"- Idioma predominante: {top(lang)}",
        "",
        "## Pendências de curadoria",
        f"- Modalidades sem mapeamento explícito: {', '.join(unmapped) or 'nenhuma'}",
        f"- Categoria \"Diversos — triagem pendente\": {cat.get(FALLBACK_CATEGORY, 0)} prompts para classificar (sugestão automática por embeddings no MVP).",
        "- Campo Observações da planilha: vazio em todos os registros — dicas das especialistas ainda não foram extraídas.",
        "- Links de origem apontam para áreas de membros (Hotmart, Kiwify, sites próprios): não são acessados pelo app; ficam apenas como referência de rastreabilidade.",
        "",
    ]
    REPORT.write_text("\n".join(L), encoding="utf-8")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
