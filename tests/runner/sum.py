"""sum.py base.txt run.log...: prints the tests that fail, or that check less than in base.txt."""

import os
import sys

with open(sys.argv[1], encoding="utf-8") as file:
    base = {line.split()[0]: int(line.split()[1]) for line in file}
times = {}
checks = 0
problems = 0
failed = 0


def close_test(time: str = "") -> None:
    """Counts the current test. Tests that quit the app themselves do not reach their END line."""
    global checks, problems, failed, test
    times[test] = time or "5000"
    checks += passed
    if fails or (not skipped and passed < base.get(test, 0)):
        problems += 1
        failed += bool(fails)
        print(test, "passes", passed, "before", base.get(test), *["\n    " + x for x in fails[:5]])
    test = None


for path in sys.argv[2:]:
    test = None
    is_finished = False
    was_run = False
    for line in open(path, encoding="utf-8", errors="replace"):
        if line.startswith("TEST "):
            if test and is_finished:
                close_test()
            elif test:
                failed += 1
                print("STOPPED in", test, path)
            test, passed, fails, skipped = line.split()[1], 0, [], False
            is_finished = False
            was_run = True
        elif line.startswith("PASS "):
            passed += 1
        elif line.startswith("SKIP "):
            skipped = True
            print(test, line.strip())
        elif line.startswith("FAILS "):
            is_finished = True
        elif not test and ("SCRIPT ERROR" in line or line.startswith("FAIL ")):
            failed += 1
            print("Between the tests:", line.strip()[:200], path)
        elif line.startswith("FAIL ") or "SCRIPT ERROR" in line:
            fails.append(line.strip()[:200])
        elif line.startswith("END "):
            close_test(line.split()[-1])
        elif "Program crashed" in line and not test:
            # The rest of the tests of this launch did not run.
            failed += 1
            print("CRASHED after a test", path)
    if test and is_finished:
        close_test()
    elif test or not was_run:
        failed += 1
        print("STOPPED in", test, path)
old = {}
if os.path.exists("times.txt"):
    with open("times.txt", encoding="utf-8") as file:
        old = dict(line.split() for line in file)
with open("times.txt", "w", encoding="utf-8") as file:
    file.writelines(f"{name} {time}\n" for name, time in (old | times).items())
print(len(times), "tests,", checks, "checks, fail:", failed, "- fewer checks:", problems - failed)
sys.exit(1 if failed else 0)
