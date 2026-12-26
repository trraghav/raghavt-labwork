-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- Qwen3.5 with 4 billion parameters, licence Apache 2.0, as one 2.7 GB file from Hugging Face.
-- It runs on the CPU inside Postgres. No prompt and no customer data leave this container.
select aidb.create_model(
  name     => 'fraud_llm',
  provider => 'llamacpp_generate',
  config   => jsonb_build_object(
    'hf_model',    'unsloth/Qwen3.5-4B-GGUF',
    'model_file',  'Qwen3.5-4B-Q4_K_M.gguf',
    'revision',    'e87f176479d0855a907a41277aca2f8ee7a09523',
    'cache_dir',   '/var/lib/pgsql/models',
    'n_ctx',       16384,
    'max_tokens',  900,
    'temperature', 0,
    'thinking',    false));
