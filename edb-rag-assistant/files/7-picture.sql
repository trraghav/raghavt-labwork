-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- A photo of a red light -> the closest saved picture -> its saved text -> a second search, in the manual -> the answer.
\set QUIET on
\pset footer off
set client_min_messages = warning;
\set question 'What do I do now?'
select count(*) = 0 as missing from aidb.knowledge_bases where name = 'public.pictures_kb' \gset
\if :missing
select aidb.create_pipeline(
  name => 'pictures', source => 'pictures', source_key_column => 'id', source_data_column => 'picture',
  step_1 => 'KnowledgeBase', step_1_options => aidb.knowledge_base_config('clip', 'Image', 'Cosine'),
  destination => 'pictures_kb') \g /dev/null
select aidb.run_pipeline('pictures') \g /dev/null
\endif
\echo question: customer-red-light.png, and: :question

create temp table pics as
select row_number() over (order by r.distance) as place, round(r.distance::numeric, 4) as distance, p.name, p.meaning
from aidb.retrieve_key('public.pictures_kb', pg_read_binary_file('/lab/data/pictures/customer-red-light.png'), 7) r
join pictures p on p.id::text = r.key;
\echo 1. closest pictures
select * from pics order by place;
select round(max(distance) filter (where place = 2) - max(distance) filter (where place = 1), 4) as gap_to_the_second from pics;
select meaning from pics where place = 1 \gset

\echo 2. second search, in the manual, with the text of that picture and the question: :meaning :question
create temp table found as
select row_number() over (order by distance) as place, round(distance::numeric, 4) as distance, intermediate_steps->0->>'value' as chunk
from aidb.retrieve_text('public.manual_kb', :'meaning' || ' ' || :'question', 3, false);
select * from found order by place;

\echo 3. answer. The LLM gets text only, it never sees the photo
select aidb.generate_text('writer',
  format(E'Answer in at most three short sentences, using only this text:\n%s\nQuestion: My machine shows this: "%s" %s', string_agg(chunk, E'\n' order by place), :'meaning', :'question')) as answer
from found \gset
\echo answer: :answer
