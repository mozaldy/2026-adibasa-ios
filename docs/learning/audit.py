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
    names = ["UserProgress", "LearningCourse", "CafeLesson", "CurriculumModels", "ArekanPersona", "ChatModels"]
    sources = [ROOT / f"adibasa/Core/Models/{name}.swift" for name in names]
    with tempfile.TemporaryDirectory() as temp:
        binary = Path(temp) / "export"
        subprocess.run(["swiftc", *sources, ROOT / "adibasa/Core/AI/ModelSpec.swift",
                        HERE / "export.swift", "-o", binary], check=True)
        return json.loads(subprocess.check_output([binary], cwd=ROOT))


def tokens(text):
    return re.findall(r"\w+(?:[-']\w+)*", unicodedata.normalize("NFC", text).casefold())


def phrases(text, sizes):
    words = tokens(text)
    return {" ".join(words[i:i+n]) for n in sizes for i in range(len(words)-n+1)}


def corpus(path, tasks, sizes):
    counts = Counter()
    total = 0
    with path.open() as stream:
        for line in stream:
            row = json.loads(line)
            if row["task"] not in tasks:
                continue
            final = row["messages"][-1]
            assert final["role"] == "assistant"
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
    dictionary = {}
    for row in json.loads((ROOT / "adibasa/Resources/Data/kamus_jawa_indo.json").read_text()):
        dictionary.setdefault(row["word"].casefold(), []).append(row)
    targets = Counter(i["target"].strip().casefold() for i in data["items"])
    cards = {c.casefold() for i in data["items"] for c in i["cards"]}
    print(len(data["items"]), "challenges in", len({i["lesson"] for i in data["items"]}), "lessons")
    print("Targets without exact entries:", sorted(targets.keys() - dictionary.keys()))
    print("Matching labels without exact entries (slash pairs kept intact):", sorted(cards - dictionary.keys()))
    print("Matching labels outside target list:", sorted(cards - targets.keys()))
    sizes = {1} | {len(tokens(t)) for t in targets}
    train = args.lm / "dataset_v3_combined/train.jsonl"
    total, counts = corpus(train, {"arekan_reply", "arekan_persona_banter", "arekan_memory_v3"}, sizes)
    print("v3 final Arekan training replies:", total, "train SHA256:", digest(train))
    print("target | challenges | dictionary senses | v3 final replies containing target")
    for t, n in targets.items():
        print(t, n, len(dictionary.get(t, [])), counts[t], sep=" | ")
    print("Candidate variants for review:", {w: counts[w] for w in ("pedes", "isuk")})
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
        for word in targets:
            if len(dictionary.get(word, [])) != 1:
                print("Needs manual sense selection:", word)
                continue
            entry = dictionary[word][0]
            gloss = entry["definition"]
            # Snapshot of the Kamus practice draft and a proposed alternative.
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
