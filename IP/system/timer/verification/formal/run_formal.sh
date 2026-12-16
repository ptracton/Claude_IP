#!/usr/bin/env bash
# run_formal.sh — Run or clean SymbiYosys formal verification for all timer protocols.
#
# A thin wrapper around verification/tools/formal_timer.py --tool sby, which writes the
# flat wrappers and .sby files (verification/work/sby/) from the RTL on every run.
#
# Usage:
#   ./run_formal.sh               # BMC + cover, all protocols, depth 20
#   ./run_formal.sh --depth 30    # any formal_timer.py option
#   ./run_formal.sh --clean       # remove all formal run directories and results
#
# Results: verification/formal/results.log; exits non-zero on any failure.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export CLAUDE_TIMER_PATH="${CLAUDE_TIMER_PATH:-$(cd "${SCRIPT_DIR}/../.." && pwd)}"

if [[ "${1:-}" == "--clean" ]]; then
  exec python3 "${CLAUDE_TIMER_PATH}/verification/tools/formal_timer.py" --clean
fi
exec python3 "${CLAUDE_TIMER_PATH}/verification/tools/formal_timer.py" --tool sby "$@"
