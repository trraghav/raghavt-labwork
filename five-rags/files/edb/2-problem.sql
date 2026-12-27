-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- The problem: the LLM has never seen our manual.
\set QUIET on
\pset footer off
set client_min_messages = warning;
\echo question: My coffee machine shows error E4. What does it mean?
select aidb.generate_text('writer',
  'Answer in one short sentence. My coffee machine shows error E4. What does it mean?') as answer \gset
\echo answer without the manual: :answer
\echo ::result edb_problem=:answer
