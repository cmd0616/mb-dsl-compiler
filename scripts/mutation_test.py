#!/usr/bin/env python3
"""Lightweight mutation testing for mb-dsl-compiler.

Applies single-point arithmetic / boolean / comparison mutations to a
temporary copy of the project and runs `moon test` for each mutant.
A mutant is "killed" when the suite fails (including compile errors).
"""

import os
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TARGETS = ["semantic.mbt", "eval_value.mbt", "parser.mbt", "module.mbt", "lsp_symbols.mbt"]
OPERATORS = [
    (" + ", " - "),
    (" == ", " != "),
    (" && ", " || "),
    (" >= ", " <= "),
]
MAX_PER_FILE = 2
MAX_TOTAL = 10
EXCLUDE_DIRS = {"_build", "coverage", ".git", ".codebuddy"}
EXCLUDE_PREFIXES = (".lsp-",)


def run_tests(cwd):
    result = subprocess.run(
        ["moon", "test", "--no-render"],
        cwd=cwd,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
    )
    return result.returncode != 0, result.stdout.decode("utf-8", "replace")


def copy_project(dest):
    for name in os.listdir(ROOT):
        if name in EXCLUDE_DIRS or name.startswith(EXCLUDE_PREFIXES):
            continue
        source = os.path.join(ROOT, name)
        target = os.path.join(dest, name)
        if os.path.isdir(source):
            shutil.copytree(source, target, dirs_exist_ok=True)
        else:
            shutil.copy2(source, target)


def collect_mutants():
    mutants = []
    for filename in TARGETS:
        path = os.path.join(ROOT, filename)
        if not os.path.isfile(path):
            continue
        with open(path, encoding="utf-8") as handle:
            content = handle.read()
        count = 0
        for old, new in OPERATORS:
            for match in re.finditer(re.escape(old), content):
                mutants.append((filename, match.start(), len(old), new, content))
                count += 1
                if count >= MAX_PER_FILE:
                    break
            if count >= MAX_PER_FILE:
                break
        if len(mutants) >= MAX_TOTAL:
            break
    return mutants[:MAX_TOTAL]


def main():
    failed, output = run_tests(ROOT)
    if failed:
        print("Baseline test suite is failing; aborting mutation testing.")
        print(output[-2000:])
        return 1
    print("Baseline: PASS")

    mutants = collect_mutants()
    killed = 0
    survived = 0
    lines = ["Mutation testing report", "=======================", "Baseline: PASS", ""]
    with tempfile.TemporaryDirectory(prefix="mb-dsl-mut-") as tmp:
        for index, (filename, pos, length, replacement, content) in enumerate(mutants, 1):
            copy_project(tmp)
            target = os.path.join(tmp, filename)
            mutated = content[:pos] + replacement + content[pos + length:]
            with open(target, "w", encoding="utf-8") as handle:
                handle.write(mutated)
            failed, _ = run_tests(tmp)
            label = "M%02d %s@%d '%s'" % (index, filename, pos, replacement.strip())
            if failed:
                killed += 1
                lines.append(label + ": KILLED")
            else:
                survived += 1
                lines.append(label + ": SURVIVED")

    total = killed + survived
    score = 100.0 * killed / total if total else 0.0
    lines += [
        "",
        "Mutants: %d" % total,
        "Killed: %d" % killed,
        "Survived: %d" % survived,
        "Mutation score: %.1f%%" % score,
    ]
    report = "\n".join(lines) + "\n"
    os.makedirs(os.path.join(ROOT, "coverage"), exist_ok=True)
    with open(os.path.join(ROOT, "coverage", "mutation.txt"), "w", encoding="utf-8") as handle:
        handle.write(report)
    print(report)
    return 0


if __name__ == "__main__":
    sys.exit(main())
