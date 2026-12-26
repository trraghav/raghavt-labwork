-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- The policy: a PDF in MinIO. Parse it, cut it into pieces, turn each piece into a vector.
select destination from aidb.create_pipeline(
  name           => 'policy',
  source         => 'policy_files',
  step_1         => 'ParsePdf',
  step_2         => 'ChunkText',
  step_2_options => aidb.chunk_text_config(desired_length => 900)
                    || '{"intermediate_destination": {"enabled": true, "destination": "policy_text"}}',
  step_3         => 'KnowledgeBase',
  step_3_options => aidb.knowledge_base_config('bge-small-en-v1.5-f16', 'Text', 'Cosine', aidb.vector_index_hnsw_config()),
  destination    => 'policy_kb');
select aidb.run_pipeline('policy');

-- Closed cases: rows of a table. Live: a new case can be found as soon as it is saved.
select destination from aidb.create_pipeline(
  name               => 'past_cases',
  source             => 'past_cases',
  source_key_column  => 'case_id',
  source_data_column => 'summary',
  step_1             => 'KnowledgeBase',
  step_1_options     => aidb.knowledge_base_config('bge-small-en-v1.5-f16', 'Text', 'Cosine', aidb.vector_index_hnsw_config()),
  destination        => 'past_cases_kb',
  auto_processing    => 'Live');
select aidb.run_pipeline('past_cases');

-- Searching needs AIDB's own tables. The agent will not get those, only two functions that search for it.
create role kb_search nologin;
grant aidb_users to kb_search;
grant select on policy_kb, policy_text, past_cases, past_cases_kb to kb_search;
create function search_policy(question text) returns table (policy_text text)
language sql security definer set search_path = pg_catalog, public, pg_temp as $$
  select t.value from aidb.retrieve_key('public.policy_kb', question, 2, false) r
  join public.policy_text t on t.source_id = r.key and t.part_ids = r.part_ids[1:2] order by r.distance
$$;
create function search_past_cases(description text) returns table (case_id text, summary text)
language sql security definer set search_path = pg_catalog, public, pg_temp as $$
  select key, value from aidb.retrieve_text('public.past_cases_kb', description, 3) order by distance
$$;
alter function search_policy owner to kb_search;
alter function search_past_cases owner to kb_search;
revoke execute on function search_policy, search_past_cases from public;
