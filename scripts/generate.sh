#!/usr/bin/env bash
# Generates src/ExpCmsModels.pas and src/ExpCmsClient.pas from schema/exponential-core.openapi.json
# (scripts/generate.py). Never edit the generated files: change the generator and run this again.
set -euo pipefail
cd "$(dirname "$0")/.."
python3 scripts/generate.py
