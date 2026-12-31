#!/bin/bash
# Checks formatting, shell scripts and workflows. With --fix, applies Swift formatting.
# With --swift or --scripts, runs only that part.
set -euo pipefail
cd "$(dirname "$0")/.."

what="${1:-all}"
if [[ "$what" == --fix ]]; then
    swift format --in-place --recursive --parallel Package.swift Sources Tests scripts
    exit
fi
if [[ "$what" != --scripts ]]; then
    swift format lint --strict --recursive --parallel Package.swift Sources Tests scripts
fi
if [[ "$what" != --swift ]]; then
    shellcheck scripts/*.sh
    actionlint
fi
