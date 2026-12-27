-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- One setting, plus one run to catch up. Then the PDF changes twice more, and nobody runs the pipeline.
\set QUIET on
\pset footer off
set client_min_messages = warning;
select aidb.update_pipeline('manual', auto_processing => 'Live') \g /dev/null
\echo right after the switch: the copy is still old
select value as saved_chunk from manual_chunks where value like 'Cleaning%';
select aidb.run_pipeline('manual') \g /dev/null
\echo after one run
select value as saved_chunk from manual_chunks where value like 'Cleaning%';
select pipeline, "auto processing", "Status" from aidb.pipeline_metrics where pipeline = 'manual';
\set question 'Can I clean my machine with vinegar?'
\ir ask.sql

\echo
\echo from now on, saving the PDF is enough. First the old one, then the new one again:
\timing on
update manuals set pdf = pg_read_binary_file('/lab/data/pdf/mini-manual-old.pdf') where id = 1;
\timing off
select value as saved_chunk from manual_chunks where value like 'Cleaning%';
\timing on
update manuals set pdf = pg_read_binary_file('/lab/data/pdf/mini-manual-new.pdf') where id = 1;
\timing off
select value as saved_chunk from manual_chunks where value like 'Cleaning%';
