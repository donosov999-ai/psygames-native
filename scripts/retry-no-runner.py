#!/usr/bin/env python3
"""Решает, повторять ли прогон: да — только если ВСЕ незелёные задания остались без машины GitHub.

  retry-no-runner.py <owner/repo> <run_id> <attempt>   печатает id задания, «failed» или «no»

Задание без машины выглядит так (прогон 53004412657, 31.12.2026): conclusion = cancelled, ни одного
шага, в заметках «The job was not acquired by Runner of type hosted…». Одна настоящая поломка или
отмена рядом — не повторяем: красное должно остаться красным.
"""
import json
import subprocess
import sys

NO_RUNNER = "was not acquired by Runner"


def decide(jobs, notes):
    bad = [j for j in jobs if j["conclusion"] not in ("success", "skipped", "neutral")]
    if not bad or any(j["steps"] or not any(NO_RUNNER in n for n in notes(j["id"])) for j in bad):
        return "no"
    # Одно задание повторяется само по себе; несколько разом GitHub умеет только общим повтором.
    return str(bad[0]["id"]) if len(bad) == 1 else "failed"


def api(path):
    out = subprocess.run(["gh", "api", "--paginate", "--slurp", path], check=True, capture_output=True, text=True)
    return json.loads(out.stdout)


def main(repo, run, attempt):
    pages = api(f"repos/{repo}/actions/runs/{run}/attempts/{attempt}/jobs?per_page=100")
    jobs = [j for page in pages for j in page["jobs"]]
    print(decide(jobs, lambda i: [a["message"] for page in api(f"repos/{repo}/check-runs/{i}/annotations") for a in page]))


if __name__ == "__main__":
    main(*sys.argv[1:4])
