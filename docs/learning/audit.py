"""Run from the iOS repository. No network, app data or Firestore access."""
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import re
from statistics import median
import subprocess
import tempfile
import unicodedata

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent


def starter():
    model_names = [
        "UserProgress",
        "VocabularyCatalog",
        "VocabularyMastery",
        "DictionaryEntry",
        "LearningCourse",
        "CafeLesson",
        "CurriculumModels",
        "CurriculumValidator",
        "ArekanPersona",
        "ChatModels",
    ]
    sources = [ROOT / f"adibasa/Core/Models/{name}.swift" for name in model_names]
    sources.append(ROOT / "adibasa/Core/Rive/RiveCharacterSpec.swift")
    sources.append(ROOT / "adibasa/Core/AI/ModelSpec.swift")
    with tempfile.TemporaryDirectory() as temp:
        binary = Path(temp) / "export"
        subprocess.run(["swiftc", *sources, HERE / "export.swift", "-o", binary], check=True)
        return json.loads(subprocess.check_output([binary], cwd=ROOT))


def tokens(text):
    return re.findall(r"\w+(?:[-']\w+)*", unicodedata.normalize("NFC", text).casefold())


def phrases(text, sizes):
    words = tokens(text)
    return {" ".join(words[i:i+n]) for n in sizes for i in range(len(words)-n+1)}


def corpus(path, tasks, sizes):
    counts = Counter()
    total = 0
    if not path.exists():
        return total, counts
    with path.open() as stream:
        for line in stream:
            row = json.loads(line)
            if tasks is not None and row.get("task") not in tasks:
                continue
            msgs = row.get("messages", [])
            if not msgs:
                continue
            final = msgs[-1]
            if final.get("role") != "assistant":
                continue
            counts.update(phrases(final["content"], sizes))
            total += 1
    return total, counts


def digest(path):
    sha = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            sha.update(chunk)
    return sha.hexdigest()


def probe(model, prompt, seed):
    args = ["llama-completion", "-m", model, "--no-conversation", "--no-display-prompt",
            "--no-warmup", "--samplers", "penalties;top_p;temperature", "--temp", "0.6",
            "--top-p", "0.9", "--repeat-penalty", "1.08", "-c", "2048", "-n", "160",
            "-s", str(seed), "-p", prompt]
    out = subprocess.run(args, capture_output=True, text=True, timeout=90)
    if out.returncode or not out.stdout.strip():
        raise RuntimeError(out.stderr[-1000:])
    return out.stdout.split("[end of text]")[0].strip()


def summarize(path):
    rows = [json.loads(line) for line in path.read_text().splitlines()]
    for mode in ("current", "guided"):
        subset = [row for row in rows if row["mode"] == mode]
        if subset:
            short = sum(r["length"] <= 8 and r["exact"] for r in subset)
            print(mode, len(subset), "replies, median words:", median(r["length"] for r in subset),
                  "exact target in <= 8 words:", short)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lm", type=Path, default=ROOT.parent / "AdibasaLM")
    parser.add_argument("--probe", type=Path, help="Write model replies as JSONL to a new file")
    parser.add_argument("--meaning", type=Path, help="Check meanings without supplying the gloss")
    args = parser.parse_args()

    data = starter()
    dictionary_rows = json.loads((ROOT / "adibasa/Resources/Data/kamus_jawa_indo.json").read_text())
    dict_by_word = {}
    dict_by_sense = {}
    for row in dictionary_rows:
        dict_by_word.setdefault(row["word"].casefold(), []).append(row)
        if row.get("sense_id"):
            dict_by_sense[row["sense_id"]] = row

    print(f"Units: {len(data['units'])}, Lessons: {len({i['lesson'] for i in data['items']})}, Challenges: {len(data['items'])}")
    print("CurriculumValidator errors:", len(data["validationErrors"]))
    for err in data["validationErrors"]:
        print("  ERROR:", err["code"], "-", err["message"])

    for unit in data["units"]:
        print(f"  Unit {unit['canonicalId']} ({unit['title']}) | guide={unit['guidePersonaId']} -> handoff={unit['handoffPersonaId']} | lessons={unit['lessonCount']} | required={len(unit['requiredSenseIds'])}")

    core = [c for c in data["catalog"] if c["isCore"]]
    missing_dict = [c["id"] for c in core if c["id"] not in dict_by_sense and c["dictionaryWord"].casefold() not in dict_by_word]
    cards = {c.casefold() for i in data["items"] for c in i["cards"]}
    print("Core senses:", len(core), "| Missing dictionary entries:", missing_dict)
    print("Matching labels without exact entries:", sorted(cards - dict_by_word.keys()))

    sizes = {1, 2, 3} | {len(tokens(c["form"])) for c in core}
    train_v3 = args.lm / "dataset_v3_combined/train.jsonl"
    total_v3, counts_v3 = corpus(train_v3, {"arekan_reply", "arekan_persona_banter", "arekan_memory_v3"}, sizes)
    if total_v3:
        print("v3 final Arekan training replies:", total_v3, "train SHA256:", digest(train_v3))

    train_v42 = args.lm / "dataset_v42_unified/train.jsonl"
    total_v42, counts_v42 = corpus(train_v42, {"arekan_lexical_grounding"}, sizes)
    if total_v42:
        print("v4.2 lexical grounding replies:", total_v42)

    print("\nsense_id | form | register | dict_linked | v3_hits | v42_lex_hits | review_flag")
    zero_v3 = []
    for c in core:
        norm = " ".join(tokens(c["form"]))
        v3_hit = counts_v3[norm]
        v42_hit = counts_v42[norm]
        if v3_hit == 0:
            zero_v3.append((c["id"], c["form"], c["variants"]))
        linked = "yes" if c["id"] in dict_by_sense else "word-only"
        flag = "NEEDS_REVIEW" if c["needsNativeReview"] else "ok"
        print(f"{c['id']} | {c['form']} | {c['register']} | {linked} | {v3_hit} | {v42_hit} | {flag}")

    print("\nFlagged for native-speaker review:", len(data["reviewFlaggedSenseIds"]))
    for c in core:
        if c["needsNativeReview"]:
            print(f"  - {c['id']} ({c['form']}): {c['reviewNote']}")
    print("Zero exact hits in v3 corpus:", [(s, f) for s, f, _ in zero_v3])

    if not (args.probe or args.meaning):
        return
    model = args.lm / "models" / data["model"]
    if digest(model) != data["sha256"]:
        raise ValueError("Model hash differs from the app specification")
    if args.meaning:
        with args.meaning.open("x") as log:
            for word, context, gloss in json.loads((HERE / "meaning-checks.json").read_text()):
                draft = f'Dalam kalimat "{context}", apa arti "{word}" dalam bahasa Indonesia?'
                for seed in (42, 137, 2026):
                    reply = probe(model, data["prompt"].replace("__USER__", draft), seed)
                    print(json.dumps(dict(word=word, expected=gloss, seed=seed, draft=draft, reply=reply),
                                     ensure_ascii=False), file=log, flush=True)
    if not args.probe:
        return
    with args.probe.open("x") as log:
        for c in core:
            word = c["dictionaryWord"].casefold()
            if len(dict_by_word.get(word, [])) != 1:
                print("Needs manual sense selection:", word)
                continue
            entry = dict_by_word[word][0]
            gloss = entry["definition"]
            drafts = {
                "current": f'Rek, ajari aku nganggo tembung "{word}" ({gloss}) ing obrolan sedina-dina dong!',
                "guided": f'Aku pemula. "{word}" artinya "{gloss}". Contoh: {entry["example_sentence"]} '
                          f'Beri satu contoh lain dalam bahasa Jawa Arekan memakai "{word}". Maksimal 8 kata.',
            }
            for mode, draft in drafts.items():
                for seed in (42, 137, 2026):
                    reply = probe(model, data["prompt"].replace("__USER__", draft), seed)
                    result = dict(word=word, mode=mode, seed=seed, draft=draft, reply=reply,
                                  exact=word in phrases(reply, sizes), length=len(tokens(reply)))
                    print(json.dumps(result, ensure_ascii=False), file=log, flush=True)
    summarize(args.probe)


if __name__ == "__main__":
    main()
