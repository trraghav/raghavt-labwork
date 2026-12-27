-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- Vector RAG: search by meaning.
\set QUIET on
\pset footer off
set client_min_messages = warning;
\set question 'My coffee tastes weak. What do I do?'
\echo question: :question

\echo find: the closest chunks
-- 'false' keeps several chunks of the same manual. Without it you get only the best chunk of each source row.
select round(distance::numeric, 4) as distance, intermediate_steps->0->>'value' as chunk
from aidb.retrieve_text('public.manual_kb', :'question', 3, false)
order by distance;

\echo find, add and write in one statement
select aidb.generate_text('writer',
  format('Answer in one short sentence, using only this text: %s Question: %s', intermediate_steps->0->>'value', :'question')) as answer
from aidb.retrieve_text('public.manual_kb', :'question', 1) \gset
\echo answer: :answer
\echo ::result edb_vector=:answer

\echo Now the manual changes: "use a finer grind" becomes "use a finer grind and less water"
update manual set body = replace(body, 'a finer grind.', 'a finer grind and less water.');
select intermediate_steps->0->>'value' as search_finds_at_once
from aidb.retrieve_text('public.manual_kb', :'question', 1);
update manual set body = replace(body, 'a finer grind and less water.', 'a finer grind.');
