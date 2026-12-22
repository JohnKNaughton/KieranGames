#!/usr/bin/env python3
"""Trivia Survival Island — Category-Agnostic Question Bank Tool.

Fetches open-licensed trivia packs (Open Trivia DB CC BY-SA 4.0 & The Trivia API CC BY-NC 4.0),
validates & deduplicates all JSON packs, builds manifest.json, and provides clean
export/import hooks for unsupervised clustering experiments.

Usage:
  python tools/trivia_bank_tool.py --fetch-opentdb --count 500
  python tools/trivia_bank_tool.py --fetch-trivia-api --count 500
  python tools/trivia_bank_tool.py --dedup --validate --build-manifest
  python tools/trivia_bank_tool.py --export-for-ml
  python tools/trivia_bank_tool.py --import-clusters clusters.json
"""

import argparse
import csv
import html
import json
import re
import sys
import time
import urllib.error
import urllib.request
from collections import Counter
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TRIVIA_DIR = ROOT / "assets" / "trivia"
MANIFEST_PATH = TRIVIA_DIR / "manifest.json"
OPENTDB_PACK = TRIVIA_DIR / "pack_opentdb.json"
TRIVIA_API_PACK = TRIVIA_DIR / "pack_trivia_api.json"

VALID_SOURCE_TYPES = {
    "open_trivia_db",
    "the_trivia_api",
    "ai_authored",
    "jeopardy_clone",
    "other_database",
}

BAD_OPTION_PATTERNS = [
    r"\ball of the above\b",
    r"\bnone of the above\b",
    r"\bboth [a-d] and [a-d]\b",
    r"\ball of these\b",
    r"\bnone of these\b",
]


def norm_text(s: str) -> str:
    s = html.unescape(s or "").strip().lower()
    s = re.sub(r"[^a-z0-9]+", " ", s)
    return re.sub(r"\s+", " ", s).strip()


def clean_str(s: str) -> str:
    s = html.unescape(s or "")
    s = s.replace("\u00a0", " ").replace("\u2019", "'").replace("\u2018", "'")
    s = s.replace("\u201c", '"').replace("\u201d", '"').replace("\u2013", "-").replace("\u2014", "—")
    return re.sub(r"\s+", " ", s).strip()


def has_html_entity(s: str) -> bool:
    return bool(re.search(r"&(?:#\d+|#x[0-9a-fA-F]+|[a-zA-Z]+);", s or ""))


def is_bad_option(s: str) -> bool:
    low = (s or "").strip().lower()
    if not low:
        return True
    for pat in BAD_OPTION_PATTERNS:
        if re.search(pat, low):
            return True
    return False


def fetch_json(url: str):
    req = urllib.request.Request(url, headers={"User-Agent": "TriviaSurvivalIsland/1.0"})
    with urllib.request.urlopen(req, timeout=20) as resp:
        return json.loads(resp.read().decode("utf-8"))


def fetch_opentdb(target_count: int) -> None:
    TRIVIA_DIR.mkdir(parents=True, exist_ok=True)
    tok_resp = fetch_json("https://opentdb.com/api_token.php?command=request")
    token = tok_resp.get("token", "")
    if not token:
        raise RuntimeError(f"Failed to acquire OpenTDB session token: {tok_resp}")

    seen_q = set()
    items = []
    today = date.today().isoformat()
    diff_map = {"easy": 1, "medium": 3, "hard": 5}

    batch = 0
    while len(items) < target_count and batch < 24:
        batch += 1
        if batch > 1:
            time.sleep(5.2)  # OpenTDB rate limit: 1 req / 5s
        url = f"https://opentdb.com/api.php?amount=50&type=multiple&token={token}"
        try:
            data = fetch_json(url)
        except urllib.error.HTTPError as e:
            if e.code == 429:
                print(f"  [OpenTDB] rate-limited on batch {batch}, sleeping 6s...", flush=True)
                time.sleep(6.0)
                continue
            raise

        code = int(data.get("response_code", -1))
        if code == 5:
            print(f"  [OpenTDB] code 5 on batch {batch}, sleeping 6s...", flush=True)
            time.sleep(6.0)
            continue
        if code != 0:
            print(f"  [OpenTDB] stopped with response_code={code} after {len(items)} items.", flush=True)
            break

        added = 0
        for row in data.get("results", []):
            q = clean_str(row.get("question", ""))
            ans = clean_str(row.get("correct_answer", ""))
            dists = [clean_str(x) for x in row.get("incorrect_answers", [])]
            if not q or not ans or len(dists) != 3:
                continue
            if is_bad_option(ans) or any(is_bad_option(d) for d in dists):
                continue
            if len({norm_text(ans)} | {norm_text(d) for d in dists}) != 4:
                continue
            if len(q) < 16 or len(q) > 260:
                continue
            qn = norm_text(q)
            if qn in seen_q:
                continue
            seen_q.add(qn)

            src_diff = str(row.get("difficulty", "medium")).lower()
            src_cat = clean_str(row.get("category", ""))
            items.append({
                "id": f"tsi_otdb_{len(items) + 1:04d}",
                "question": q,
                "answer": ans,
                "distractors": dists,
                "difficulty": diff_map.get(src_diff, 3),
                "source_type": "open_trivia_db",
                "source_detail": "Open Trivia DB (CC BY-SA 4.0)",
                "source_date": today,
                "show_type": "",
                "source_category": src_cat,
                "source_difficulty": src_diff,
            })
            added += 1
            if len(items) >= target_count:
                break
        print(f"  [OpenTDB] batch {batch}: +{added} (total={len(items)})", flush=True)

    pack = {
        "pack_id": "opentdb",
        "description": "Category-agnostic random sample from Open Trivia DB (CC BY-SA 4.0).",
        "license": "CC BY-SA 4.0 (https://opentdb.com/)",
        "fetched_date": today,
        "questions": items,
    }
    OPENTDB_PACK.write_text(json.dumps(pack, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Wrote {len(items)} OpenTDB questions -> {OPENTDB_PACK}", flush=True)


def fetch_trivia_api(target_count: int) -> None:
    TRIVIA_DIR.mkdir(parents=True, exist_ok=True)
    seen_q = set()
    seen_ext_ids = set()
    items = []
    today = date.today().isoformat()
    diff_map = {"easy": 2, "medium": 3, "hard": 5}

    batch = 0
    while len(items) < target_count and batch < 30:
        batch += 1
        if batch > 1:
            time.sleep(0.5)
        url = "https://the-trivia-api.com/v2/questions?limit=50"
        try:
            rows = fetch_json(url)
        except urllib.error.HTTPError as e:
            if e.code == 429:
                print(f"  [TriviaAPI] rate-limited on batch {batch}, sleeping 4s...", flush=True)
                time.sleep(4.0)
                continue
            raise
        if not isinstance(rows, list) or not rows:
            break

        added = 0
        for row in rows:
            ext_id = str(row.get("id", "")).strip()
            if ext_id and ext_id in seen_ext_ids:
                continue
            q_obj = row.get("question", {})
            q = clean_str(q_obj.get("text", "") if isinstance(q_obj, dict) else str(q_obj))
            ans = clean_str(row.get("correctAnswer", ""))
            dists = [clean_str(x) for x in row.get("incorrectAnswers", [])]
            if not q or not ans or len(dists) != 3:
                continue
            if is_bad_option(ans) or any(is_bad_option(d) for d in dists):
                continue
            if len({norm_text(ans)} | {norm_text(d) for d in dists}) != 4:
                continue
            if len(q) < 16 or len(q) > 260:
                continue
            qn = norm_text(q)
            if qn in seen_q:
                continue
            seen_q.add(qn)
            if ext_id:
                seen_ext_ids.add(ext_id)

            src_diff = str(row.get("difficulty", "medium")).lower()
            src_cat = clean_str(str(row.get("category", "")))
            items.append({
                "id": f"tsi_tapi_{len(items) + 1:04d}",
                "question": q,
                "answer": ans,
                "distractors": dists,
                "difficulty": diff_map.get(src_diff, 3),
                "source_type": "the_trivia_api",
                "source_detail": "The Trivia API (CC BY-NC 4.0, non-commercial)",
                "source_date": today,
                "show_type": "",
                "source_category": src_cat,
                "source_difficulty": src_diff,
                "source_external_id": ext_id,
            })
            added += 1
            if len(items) >= target_count:
                break
        print(f"  [TriviaAPI] batch {batch}: +{added} (total={len(items)})", flush=True)

    pack = {
        "pack_id": "the_trivia_api",
        "description": "Category-agnostic random sample from The Trivia API (CC BY-NC 4.0, non-commercial).",
        "license": "CC BY-NC 4.0 (https://the-trivia-api.com/)",
        "fetched_date": today,
        "questions": items,
    }
    TRIVIA_API_PACK.write_text(json.dumps(pack, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Wrote {len(items)} Trivia API questions -> {TRIVIA_API_PACK}", flush=True)


def discover_packs() -> list[Path]:
    if not TRIVIA_DIR.exists():
        return []
    return sorted(p for p in TRIVIA_DIR.glob("pack_*.json") if p.is_file())


def validate_all(fix_dups: bool = False) -> tuple[bool, dict]:
    packs = discover_packs()
    errors = []
    warnings = []
    global_ids = set()
    global_qs = {}
    by_source = Counter()
    by_diff = Counter()
    pack_summaries = []
    total_q = 0

    for p in packs:
        try:
            data = json.loads(p.read_text(encoding="utf-8"))
        except Exception as exc:
            errors.append(f"{p.name}: JSON parse error: {exc}")
            continue

        qs = data.get("questions", [])
        if not isinstance(qs, list):
            errors.append(f"{p.name}: 'questions' must be a list")
            continue

        kept = []
        removed_dups = 0
        for idx, item in enumerate(qs):
            ctx = f"{p.name}[{idx}] ({item.get('id', '?')})"
            qid = str(item.get("id", "")).strip()
            q = str(item.get("question", "")).strip()
            ans = str(item.get("answer", "")).strip()
            dists = item.get("distractors", [])
            st = str(item.get("source_type", "")).strip()
            sd = str(item.get("source_detail", "")).strip()
            sdate = str(item.get("source_date", "")).strip()
            diff = item.get("difficulty", 3)

            if not qid:
                errors.append(f"{ctx}: missing id")
            elif qid in global_ids:
                errors.append(f"{ctx}: duplicate id '{qid}'")
            if not q or len(q) < 12:
                errors.append(f"{ctx}: question too short or empty")
            if not ans:
                errors.append(f"{ctx}: empty answer")
            if not isinstance(dists, list) or len(dists) != 3:
                errors.append(f"{ctx}: distractors must have exactly 3 items")
            else:
                opts = [ans] + [str(d).strip() for d in dists]
                if any(is_bad_option(o) for o in opts):
                    errors.append(f"{ctx}: invalid/placeholder option in {opts}")
                if len({norm_text(o) for o in opts}) != 4:
                    errors.append(f"{ctx}: answer/distractors not all distinct: {opts}")
                if any(has_html_entity(o) for o in opts) or has_html_entity(q):
                    errors.append(f"{ctx}: unescaped HTML entity found")
                avg_d = sum(len(d) for d in dists) / 3.0
                if avg_d > 0 and len(ans) > max(28, avg_d * 2.6):
                    warnings.append(f"{ctx}: answer much longer than distractors ('{ans}')")

            if st not in VALID_SOURCE_TYPES:
                errors.append(f"{ctx}: invalid source_type '{st}'")
            if not sd:
                errors.append(f"{ctx}: missing source_detail")
            if not re.match(r"^\d{4}-\d{2}-\d{2}$", sdate):
                errors.append(f"{ctx}: invalid source_date '{sdate}' (expected YYYY-MM-DD)")
            if not isinstance(diff, int) or diff < 1 or diff > 5:
                errors.append(f"{ctx}: difficulty must be int 1..5 (got {diff})")

            qn = norm_text(q)
            if qn in global_qs:
                if fix_dups:
                    removed_dups += 1
                    continue
                errors.append(f"{ctx}: duplicate question already in {global_qs[qn]}: '{q[:70]}'")
            else:
                global_qs[qn] = ctx

            global_ids.add(qid)
            by_source[st] += 1
            by_diff[diff] += 1
            kept.append(item)

        if fix_dups and removed_dups > 0:
            data["questions"] = kept
            p.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
            print(f"  deduped {p.name}: removed {removed_dups} duplicate(s)", flush=True)

        total_q += len(kept)
        pack_summaries.append({
            "pack_id": str(data.get("pack_id", p.stem)),
            "file": p.name,
            "count": len(kept),
            "description": str(data.get("description", "")),
        })

    print(f"Validated {len(packs)} pack(s), {total_q} total questions.")
    print(f"  By source_type: {dict(by_source)}")
    print(f"  By difficulty : {dict(sorted(by_diff.items()))}")
    if warnings:
        print(f"  Warnings ({len(warnings)}), showing up to 8:")
        for w in warnings[:8]:
            print(f"    WARN: {w}")
    if errors:
        print(f"  ERRORS ({len(errors)}), showing up to 25:")
        for e in errors[:25]:
            print(f"    ERR : {e}")
        return False, {}

    manifest = {
        "schema_version": 1,
        "updated_date": date.today().isoformat(),
        "total_questions": total_q,
        "counts_by_source_type": dict(by_source),
        "counts_by_difficulty": {str(k): v for k, v in sorted(by_diff.items())},
        "supported_source_types": sorted(VALID_SOURCE_TYPES),
        "packs": pack_summaries,
    }
    return True, manifest


def export_for_ml() -> None:
    """Export all questions as flat CSV + JSONL (text + answer + provenance) for unsupervised learning."""
    packs = discover_packs()
    rows = []
    for p in packs:
        data = json.loads(p.read_text(encoding="utf-8"))
        for item in data.get("questions", []):
            rows.append({
                "id": item["id"],
                "text_for_embedding": f"{item['question']} Answer: {item['answer']}",
                "question": item["question"],
                "answer": item["answer"],
                "distractors": " | ".join(item["distractors"]),
                "difficulty": item.get("difficulty", 3),
                "source_type": item.get("source_type", ""),
                "source_detail": item.get("source_detail", ""),
                "source_date": item.get("source_date", ""),
                "show_type": item.get("show_type", ""),
                "source_category": item.get("source_category", ""),
                "cluster_id": item.get("cluster_id", ""),
                "cluster_label": item.get("cluster_label", ""),
            })
    out_csv = TRIVIA_DIR / "ml_export.csv"
    with out_csv.open("w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0].keys()) if rows else ["id"])
        w.writeheader()
        w.writerows(rows)
    print(f"Exported {len(rows)} flat rows for unsupervised learning -> {out_csv}")


def import_clusters(cluster_file: Path) -> None:
    """Apply discovered cluster IDs/labels from a JSON map {question_id: {cluster_id, cluster_label}}."""
    cmap = json.loads(cluster_file.read_text(encoding="utf-8"))
    updated = 0
    for p in discover_packs():
        data = json.loads(p.read_text(encoding="utf-8"))
        changed = False
        for item in data.get("questions", []):
            qid = item.get("id", "")
            if qid in cmap:
                info = cmap[qid]
                item["cluster_id"] = info.get("cluster_id", "")
                item["cluster_label"] = info.get("cluster_label", "")
                changed = True
                updated += 1
        if changed:
            p.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Applied discovered clusters to {updated} question(s).")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--fetch-opentdb", action="store_true")
    ap.add_argument("--fetch-trivia-api", action="store_true")
    ap.add_argument("--count", type=int, default=500)
    ap.add_argument("--validate", action="store_true")
    ap.add_argument("--dedup", action="store_true")
    ap.add_argument("--build-manifest", action="store_true")
    ap.add_argument("--export-for-ml", action="store_true")
    ap.add_argument("--import-clusters", type=str, default="")
    args = ap.parse_args()

    if args.fetch_opentdb:
        fetch_opentdb(args.count)
    if args.fetch_trivia_api:
        fetch_trivia_api(args.count)
    if args.import_clusters:
        import_clusters(Path(args.import_clusters))
    if args.validate or args.build_manifest or args.dedup:
        ok, manifest = validate_all(fix_dups=args.dedup)
        if not ok:
            return 1
        if args.build_manifest:
            MANIFEST_PATH.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
            print(f"Wrote manifest -> {MANIFEST_PATH} ({manifest['total_questions']} questions)")
    if args.export_for_ml:
        export_for_ml()
    return 0


if __name__ == "__main__":
    sys.exit(main())
