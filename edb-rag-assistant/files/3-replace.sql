-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- The shop replaces the PDF. The pipeline is at its default, so nothing else happens.
\set QUIET on
\pset footer off
set client_min_messages = warning;
update manuals set pdf = pg_read_binary_file('/lab/data/pdf/mini-manual-new.pdf') where id = 1;
\echo the table holds the new PDF
select btrim(t.text, E'\n ') as text_of_the_new_pdf from manuals, aidb.parse_pdf(pdf) t where id = 1;
\echo what the pipeline says about itself
select pipeline, "auto processing", "table: unprocessed rows", "Status" from aidb.pipeline_metrics where pipeline = 'manual';
\set question 'Can I clean my machine with vinegar?'
\ir ask.sql
