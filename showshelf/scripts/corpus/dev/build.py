#!/usr/bin/env python3
"""Writes Tests/ShowKitTests/Corpus/dev-N.json from cases_N.py. Same input, same output."""
import glob, importlib, os, re, sys

sys.dont_write_bytecode = True
here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, here)
import kit

out = os.path.join(here, "../../../Tests/ShowKitTests/Corpus")
seen = set()
for p in sorted(glob.glob(os.path.join(here, "cases_*.py"))):
    n = re.search(r"cases_(\d+)", p).group(1)
    kit.CASES.clear()
    importlib.import_module(f"cases_{n}")
    names = {c.name for c in kit.CASES}
    assert not names & seen, names & seen
    seen |= names
    kit.dump(os.path.normpath(os.path.join(out, f"dev-{n}.json")))
