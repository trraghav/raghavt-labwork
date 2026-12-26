#!/bin/sh
# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
# Register the model. The first time, AIDB downloads it.
. /steps/lib.sh

if [ "$(sql -c "select count(*) from aidb.models where name = 'fraud_llm'")" = 0 ]; then
  echo "Downloading Qwen3.5-4B, 2.7 GB, from Hugging Face. Later steps need no internet."
  start=$(date +%s)
  build 1-model
  echo "downloaded, loaded and tested in $(($(date +%s) - start)) seconds"
fi
show -c "select name, provider from aidb.models where name = 'fraud_llm'"
echo "The model says: $(sql -c "select trim(aidb.generate_text('fraud_llm', 'Reply with the word ready.'))")"
echo "::result model_gb=$(find /var/lib/pgsql/models -type f -name '*.gguf' -size +1000M -exec stat -c %s {} + | awk '{ printf "%.1f", $1 / 1e9; exit }')"
