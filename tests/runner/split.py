"""split.py N [own] tests...: spreads the tests over N lanes by the time that they took before."""

import sys

lane_count = int(sys.argv[1])
tests = sys.argv[2:]
with open("times.txt", encoding="utf-8") as file:
    times = {line.split()[0]: int(line.split()[1]) for line in file}
lanes = [[0, []] for _ in range(lane_count)]
if tests[:1] == ["own"]:
    tests = tests[1:]
    lanes[-1][0] = 100_000  # The tests with an own launch come after this lane.
for test in sorted(tests, key=lambda name: -times.get(name, 5000)):
    lane = min(lanes, key=lambda item: item[0])
    lane[0] += times.get(test, 5000) + 600
    lane[1].append(test)
for lane in lanes:
    print(*sorted(lane[1], key=lambda name: int(name[1:])))
