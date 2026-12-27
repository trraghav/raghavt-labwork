-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- Hybrid RAG: search by meaning and for the exact word, then merge the two lists. The merge is your SQL.
\set QUIET on
\pset footer off
set client_min_messages = warning;
\set question 'What does error E4 mean?'
\echo question: :question

-- Each list gives a chunk 1 / (60 + its place). The sum decides. This is called reciprocal rank fusion.
create temp table found as
with by_meaning as (
  select c.id, r.distance, row_number() over (order by r.distance) as place
  from aidb.retrieve_key('public.manual_kb', :'question', 8, false) r
  join manual_chunks c on c.source_id = r.key and c.part_ids[1] = r.part_ids[1]
), by_word as (
  select id, row_number() over (order by id) as place
  from manual_chunks
  where to_tsvector('simple', value) @@ to_tsquery('simple', substring(:'question' from '\mE[0-9]+\M'))
)
select round(coalesce(1.0 / (60 + by_meaning.place), 0) + coalesce(1.0 / (60 + by_word.place), 0), 5) as score,
       by_meaning.place as by_meaning, round(distance::numeric, 4) as distance, by_word.place as by_word, value as chunk
from manual_chunks join by_meaning using (id) left join by_word using (id)
order by score desc limit 4;

\echo find: place by meaning, place by the exact word E4, merged score
select * from found order by score desc;

\echo optional: a second model checks the order again, with one function call
select round(r.logit_score::numeric, 2) as score, r.text as chunk
from aidb.rerank_text('reranker', :'question', (select array_agg(chunk order by score desc) from found)) r
order by r.logit_score desc;

\echo add and write
select aidb.generate_text('writer',
  format('Answer in one short sentence, using only this text: %s Question: %s', chunk, :'question')) as answer
from (select chunk from found order by score desc limit 1) best \gset
\echo answer: :answer
\echo ::result edb_hybrid=:answer
