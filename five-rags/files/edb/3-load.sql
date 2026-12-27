-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- Two pipelines do the work of the indexing program: cut, make the numbers, save, and keep them up to date.
\set QUIET on
\pset footer off
set client_min_messages = warning;

-- Start over, so that this file can run again.
do $$
declare kb text;
begin
  foreach kb in array array['public.manual_kb', 'public.rules_kb'] loop
    if exists (select from aidb.knowledge_bases where name = kb) then perform aidb.delete_knowledge_base(kb); end if;
  end loop;
end $$;
drop table if exists manual_chunks;

-- The manual: cut it at every new line, then turn each chunk into numbers. 'Live': a change is worked in at once.
select aidb.create_pipeline(
  name               => 'manual',
  source             => 'manual',
  source_key_column  => 'id',
  source_data_column => 'body',
  step_1             => 'ChunkText',
  step_1_options     => aidb.chunk_text_config(desired_length => 60, delimiters => array[E'\n'])
                        || '{"intermediate_destination": {"enabled": true, "destination": "manual_chunks"}}',
  step_2             => 'KnowledgeBase',
  step_2_options     => aidb.knowledge_base_config('bge-small-en-v1.5-f16', 'Text', 'Cosine', aidb.vector_index_hnsw_config()),
  destination        => 'manual_kb',
  auto_processing    => 'Live') \g /dev/null
select aidb.run_pipeline('manual') \g /dev/null

-- The rules: one row is one chunk already.
select aidb.create_pipeline(
  name               => 'rules',
  source             => 'rules',
  source_key_column  => 'id',
  source_data_column => 'body',
  step_1             => 'KnowledgeBase',
  step_1_options     => aidb.knowledge_base_config('bge-small-en-v1.5-f16', 'Text', 'Cosine', aidb.vector_index_hnsw_config()),
  destination        => 'rules_kb',
  auto_processing    => 'Live') \g /dev/null
select aidb.run_pipeline('rules') \g /dev/null

select c.value as chunk, vector_dims(k.value) as numbers, (k.value::real[])[1:3] as first_three
from manual_kb k join manual_chunks c on c.source_id = k.source_id and c.part_ids[1] = k.part_ids[1]
order by c.part_ids;
