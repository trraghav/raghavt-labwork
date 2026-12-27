-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- Optional: the same search on Vector Plus, EDB's own index. It puts similar numbers into groups and opens only the nearest groups.
\set QUIET on
\pset footer off
set client_min_messages = warning;
create extension if not exists edb_vectorplus;

do $$ begin
  if exists (select from aidb.knowledge_bases where name = 'public.manual_plus_kb') then perform aidb.delete_knowledge_base('public.manual_plus_kb'); end if;
end $$;
drop table if exists manual_plus_chunks;
select aidb.create_pipeline(
  name               => 'manual_plus',
  source             => 'manual',
  source_key_column  => 'id',
  source_data_column => 'body',
  step_1             => 'ChunkText',
  step_1_options     => aidb.chunk_text_config(desired_length => 60, delimiters => array[E'\n'])
                        || '{"intermediate_destination": {"enabled": true, "destination": "manual_plus_chunks"}}',
  step_2             => 'KnowledgeBase',
  step_2_options     => aidb.knowledge_base_config('bge-small-en-v1.5-f16', 'Text', 'Cosine', aidb.vector_index_ivfplus_config()),
  destination        => 'manual_plus_kb') \g /dev/null
select aidb.run_pipeline('manual_plus') \g /dev/null

\echo only the index differs
select tablename as knowledge_base, indexdef as index from pg_indexes where indexname like 'vdx_manual%' order by 1;

\echo the same question
select round(distance::numeric, 4) as distance, intermediate_steps->0->>'value' as chunk
from aidb.retrieve_text('public.manual_plus_kb', 'My coffee tastes weak. What do I do?', 3, false)
order by distance;

\echo Postgres reads eight chunks without any index. Told not to, it uses Vector Plus:
set enable_seqscan = off;
explain (costs off) select id from manual_plus_kb
order by value <=> aidb.encode_text_query('bge-small-en-v1.5-f16', 'My coffee tastes weak. What do I do?')::vector limit 3;
