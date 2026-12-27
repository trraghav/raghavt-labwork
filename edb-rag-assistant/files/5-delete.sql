-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- The shop withdraws the second PDF, the descaling tips. Under Live one DELETE is all.
\set QUIET on
\pset footer off
set client_min_messages = warning;
\set question 'How do I remove limescale?'
\echo before
\ir ask.sql
delete from manuals where id = 2;
\echo
\echo after: delete from manuals where id = 2
select (select count(*) from manual_chunks where source_id = '2') as its_chunks, (select count(*) from manual_kb where source_id = '2') as its_numbers;
\ir ask.sql
