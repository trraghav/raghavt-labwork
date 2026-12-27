#!/bin/sh
# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
# Install the Python libraries and download the four models, 3.6 GB. Both stay in the volume until you clean up.
set -eu
[ -x /work/venv/bin/python ] || /usr/local/bin/python -m venv /work/venv
/work/venv/bin/pip install --quiet --disable-pip-version-check -r /lab/open/requirements.txt
/work/venv/bin/python /lab/open/download.py
/work/venv/bin/python - <<'PY'
from lib import ask
print("The model says:", ask("Reply with the word ready."))
PY
