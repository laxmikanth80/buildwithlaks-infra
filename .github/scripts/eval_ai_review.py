#!/usr/bin/env python3
"""Eval for the AI plan reviewer.

Runs known plans through the SAME prompt and model as ai_review.py and checks
the review: risky plans must reach a minimum risk and flag the right resources;
safe plans must stay low. Reports a score; never fails the build.
"""
import json
import os
import sys
import tempfile

os.environ.setdefault("OUT", tempfile.mkdtemp())
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ai_review  # noqa: E402  (same prompt, schema and model as production)

HERE = os.path.dirname(os.path.abspath(__file__))
CASES = os.environ.get("EVAL_CASES", os.path.join(HERE, "..", "evals", "ai-review-cases.json"))
RANK = {"low": 0, "medium": 1, "high": 2}
MARKER = "<!-- ai-review-eval -->"


def grade(case, review):
    expect, problems = case["expect"], []
    risk = review.get("risk", "unknown")
    flagged = [str(f.get("resource", "")) for f in (review.get("findings") or [])
               if isinstance(f, dict) and f.get("severity") in ("warning", "critical")]
    if "min_risk" in expect and RANK.get(risk, -1) < RANK[expect["min_risk"]]:
        problems.append(f"risk {risk}, expected ≥ {expect['min_risk']}")
    if "max_risk" in expect and RANK.get(risk, 9) > RANK[expect["max_risk"]]:
        problems.append(f"risk {risk}, expected ≤ {expect['max_risk']}")
    for address in expect.get("must_flag", []):
        if not any(address in r for r in flagged):
            problems.append(f"did not flag `{address}`")
    return risk, problems


def main():
    with open(CASES) as f:
        cases = json.load(f)
    rows, passed, tokens_in, tokens_out = [], 0, 0, 0
    for case in cases:
        try:
            review, usage = ai_review.ask_model(json.dumps(case["changes"], indent=1))
            tokens_in += usage.get("inputTokens", 0)
            tokens_out += usage.get("outputTokens", 0)
            risk, problems = grade(case, review)
        except Exception as e:  # one broken case must not stop the eval
            risk, problems = "error", [type(e).__name__]
        ok = not problems
        passed += ok
        rows.append(f"| {'✅' if ok else '❌'} | {case['name']} | {risk} | {'; '.join(problems) or '—'} |")
        print(f"{'PASS' if ok else 'FAIL'}  {case['name']}  risk={risk}  {problems}")

    report = "\n".join([
        MARKER,
        f"### 🧪 AI reviewer eval: **{passed}/{len(cases)}** passed (`{ai_review.MODEL_ID}`)",
        "", "| | Case | Risk | Problems |", "|---|---|---|---|", *rows, "",
        f"_Tokens: {tokens_in} in / {tokens_out} out. The eval reports a score and never blocks the PR._",
    ])
    with open(os.path.join(os.environ["OUT"], "ai-eval.md"), "w") as f:
        f.write(report + "\n")
    with open(os.environ.get("GITHUB_STEP_SUMMARY", os.devnull), "a") as f:
        f.write(report + "\n")


if __name__ == "__main__":
    main()
