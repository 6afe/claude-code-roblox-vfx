#!/usr/bin/env python3
"""Proof entry point: frame-by-frame spiky aura renders + measured gate.
Delegates to aura_gate.py (repo-local outputs in textures/aura_proof/).
Metrics are measured from pixels there — never asserted here."""
import runpy, sys
from pathlib import Path
sys.argv = [sys.argv[0], "--strict"]
runpy.run_path(str(Path(__file__).with_name("aura_gate.py")), run_name="__main__")
