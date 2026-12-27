-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- One pipeline: PDF -> text -> chunks (saved) -> numbers. Automatic updates are not mentioned, so they stay at the default.
\set QUIET on
\pset footer off
set client_min_messages = warning;
-- Run again? Then start from the first manual and without the pipeline.
select count(*) > 0 as again from aidb.pipelines where name = 'manual' \gset
\if :again
select aidb.delete_pipeline('manual') \g /dev/null
drop table if exists manual_kb, manual_chunks cascade;
delete from manuals;
insert into manuals values
  (1, 'Mini coffee machine manual', pg_read_binary_file('/lab/data/pdf/mini-manual-old.pdf')),
  (2, 'Descaling tips',             pg_read_binary_file('/lab/data/pdf/descaling-tips.pdf'));
\endif

select from aidb.create_pipeline(
  name => 'manual', source => 'manuals', source_key_column => 'id', source_data_column => 'pdf',
  step_1 => 'ParsePdf',
  step_2 => 'ChunkText',
  step_2_options => aidb.chunk_text_config(desired_length => 30, max_length => 130, delimiters => array[E'\n'])
                    || '{"intermediate_destination": {"enabled": true, "destination": "manual_chunks"}}',
  step_3 => 'KnowledgeBase',
  step_3_options => aidb.knowledge_base_config('bge-small-en-v1.5-f16', 'Text', 'Cosine', aidb.vector_index_hnsw_config()),
  destination => 'manual_kb') \g /dev/null
select aidb.run_pipeline('manual') \g /dev/null
\echo the pipeline
select pipeline, "auto processing", "Status" from aidb.pipeline_metrics where pipeline = 'manual';
\echo the saved copy: chunks, each with 384 numbers
select source_id as pdf, value as chunk from manual_chunks order by source_id, part_ids;
\set question 'Can I clean my machine with vinegar?'
\ir ask.sql
