-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- Search the same chunks by meaning and by the exact word, merge both lists in SQL, check the order with the reranker.
\set QUIET on
\pset footer off
set client_min_messages = warning;
\set question 'What does E7 mean?'
\echo question: :question

create temp table by_meaning as
select c.id, c.value as chunk, r.distance, row_number() over (order by r.distance) as place
from aidb.retrieve_key('public.manual_kb', :'question', 10, false) r
join manual_chunks c on c.source_id = r.key and c.part_ids = r.part_ids[1:cardinality(c.part_ids)];
\echo 1. by meaning only
select place, round(distance::numeric, 4) as distance, chunk from by_meaning order by place limit 5;

create temp table by_word as
select id, value as chunk, row_number() over (order by id) as place
from manual_chunks
where to_tsvector('simple', value) @@ to_tsquery('simple', substring(:'question' from '\mE[0-9]+\M'));
\echo 2. by the exact word only
select place, chunk from by_word order by place;

create temp table merged as
select round(coalesce(1.0 / (60 + m.place), 0) + coalesce(1.0 / (60 + w.place), 0), 5) as score,
       m.place as by_meaning, w.place as by_word, c.value as chunk
from manual_chunks c left join by_meaning m using (id) left join by_word w using (id)
where m.id is not null or w.id is not null;
\echo 3. merged with reciprocal rank fusion
select * from merged order by score desc limit 5;

\echo 4. the reranker reads the question with each of the five
select r.id, round(r.logit_score::numeric, 2) as score, r.text as chunk
from aidb.rerank_text('reranker', :'question', (select array_agg(chunk order by score desc) from (select * from merged order by score desc limit 5) x)) r
order by r.logit_score desc;
\echo 5. answer, from the first chunk of the merged list
select aidb.generate_text('writer', format(E'Answer in one short sentence, using only this text:\n%s\nQuestion: %s', chunk, :'question')) as answer
from (select chunk from merged order by score desc limit 1) x \gset
\echo answer: :answer
