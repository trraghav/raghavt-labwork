-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- Register two models. AIDB downloads each file from Hugging Face, 3.2 GB together, and runs it inside Postgres.
\set QUIET on
\pset footer off
create extension if not exists aidb cascade;

-- Qwen3.5 with 4 billion parameters: reads and writes text. The same file as in the open-source track.
select count(*) = 0 as missing from aidb.models where name = 'writer' \gset
\if :missing
select aidb.create_model(name => 'writer', provider => 'llamacpp_generate', config => jsonb_build_object(
  'hf_model', 'unsloth/Qwen3.5-4B-GGUF', 'model_file', 'Qwen3.5-4B-Q4_K_M.gguf',
  'revision', 'e87f176479d0855a907a41277aca2f8ee7a09523', 'cache_dir', '/var/lib/pgsql/models',
  'n_ctx', 8192, 'max_tokens', 600, 'temperature', 0, 'thinking', false)) \g /dev/null
\endif

-- BGE reranker: reads a question and a text together, and gives a score.
select count(*) = 0 as missing from aidb.models where name = 'reranker' \gset
\if :missing
select aidb.create_model(name => 'reranker', provider => 'llamacpp_reranking', config => jsonb_build_object(
  'hf_model', 'gpustack/bge-reranker-v2-m3-GGUF', 'model_file', 'bge-reranker-v2-m3-Q4_K_M.gguf',
  'revision', '3093af03b1a635e67b084b1d8c03c5f5e020fd05', 'cache_dir', '/var/lib/pgsql/models',
  'n_ctx', 2048)) \g /dev/null
\endif

-- AIDB knows two models that make numbers already: one for text, one for pictures. It downloads them, 0.65 GB, when
-- they are first used, in steps 3 and 8.
select name, provider from aidb.models where name in ('writer', 'reranker', 'bge-small-en-v1.5-f16', 'clip') order by name;
select aidb.generate_text('writer', 'Reply with the word ready.') as the_model_says;
