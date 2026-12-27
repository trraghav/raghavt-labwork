-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- Used by the other steps: vector RAG in one place. Find the 5 closest chunks, add them to the question, write.
\echo question: :question
drop table if exists found;
create temp table found as
select row_number() over (order by distance) as place, round(distance::numeric, 4) as distance, intermediate_steps->0->>'value' as chunk
from aidb.retrieve_text('public.manual_kb', :'question', 5, false);
select * from found order by place limit 3;
select aidb.generate_text('writer', format(E'Answer in one or two short sentences, using only this text:\n%s\nQuestion: %s',
  string_agg(chunk, E'\n' order by place), :'question')) as answer from found \gset
\echo answer: :answer
