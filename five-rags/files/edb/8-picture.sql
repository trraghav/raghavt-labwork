-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- Multimodal RAG: the question is a photo and a written text. The same pipeline and the same search, with a model for
-- pictures. The LLM gets the written question and the text saved next to the closest picture. It never sees the photo.
\set question 'What does this light mean?'
\pset footer off
\set QUIET on
set client_min_messages = warning;
do $$ begin
  if exists (select from aidb.knowledge_bases where name = 'public.pictures_kb') then perform aidb.delete_knowledge_base('public.pictures_kb'); end if;
end $$;
select aidb.create_pipeline(
  name               => 'pictures',
  source             => 'pictures',
  source_key_column  => 'id',
  source_data_column => 'picture',
  step_1             => 'KnowledgeBase',
  step_1_options     => aidb.knowledge_base_config('clip', 'Image', 'Cosine'),
  destination        => 'pictures_kb') \g /dev/null
select aidb.run_pipeline('pictures') \g /dev/null

\echo question: the photo customer-red-light.png, and: :question
\echo find: the closest pictures of the manual
create temp table found as
select round(r.distance::numeric, 4) as distance, p.name, p.meaning
from aidb.retrieve_key('public.pictures_kb', pg_read_binary_file('/lab/data/pictures/customer-red-light.png'), 4) r
join pictures p on p.id::text = r.key;
select * from found order by distance;

\echo add and write
select aidb.generate_text('writer',
  format('Answer in one short sentence, using only this text: %s Question: %s', meaning, :'question')) as answer
from (select meaning from found order by distance limit 1) best \gset
\echo answer: :answer
\echo ::result edb_picture=:answer
