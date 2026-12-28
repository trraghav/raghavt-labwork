-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- An agent made in SQL. Its purpose points at a role, and every call of a tool runs as that role.
\set QUIET on
\pset footer off
set client_min_messages = warning;
select count(*) = 0 as missing from aidb.agents where name = 'repair_agent' \gset
\if :missing
create role manual_agent_reader nologin;                    -- what the agent may read: orders, and two search functions
grant usage on schema aidb to manual_agent_reader;
grant select on orders to manual_agent_reader;
create role manual_searcher nologin;                        -- searching needs AIDB's own tables, so functions do it
grant aidb_users to manual_searcher;
grant select on rules, manuals to manual_searcher;

select aidb.create_pipeline(name => 'rules', source => 'rules', source_key_column => 'id', source_data_column => 'body',
  step_1 => 'KnowledgeBase', step_1_options => aidb.knowledge_base_config('bge-small-en-v1.5-f16', 'Text', 'Cosine'),
  destination => 'rules_kb', auto_processing => 'Live') \g /dev/null
select aidb.run_pipeline('rules') \g /dev/null
grant select on rules_kb to manual_searcher;

create function closest_rule(looking_for text) returns text language sql security definer set search_path = pg_catalog, public, pg_temp as
$$ select rules.body from aidb.retrieve_key('public.rules_kb', looking_for, 1) r join public.rules on rules.id::text = r.key $$;
create function manual_lines(looking_for text) returns setof text language sql security definer set search_path = pg_catalog, public, pg_temp as
$$ select intermediate_steps->0->>'value' from aidb.retrieve_text('public.manual_kb', looking_for, 2, false) order by distance $$;
alter function closest_rule owner to manual_searcher;
alter function manual_lines owner to manual_searcher;
revoke execute on function closest_rule, manual_lines from public;
grant execute on function closest_rule, manual_lines to manual_agent_reader;

select aidb.create_purpose('repair_help', 'manual_agent_reader', 'Read orders, shop rules and the manual, nothing else') \g /dev/null
select aidb.create_sql_tool('find_order', 'Find what a customer bought and how many months ago.',
  $$select format('%s, bought on %s, %s months ago', item, bought, extract(year from age(bought)) * 12 + extract(month from age(bought))) as fact
    from public.orders where lower(customer) = lower(${customer})$$,
  aidb.tool_params(aidb.tool_param('customer', 'TEXT', 'First name of the customer.'))) \g /dev/null
select aidb.create_sql_tool('search_rules', 'Search the shop rules (warranty, returns, delivery) by meaning. Returns the closest rule.',
  'select public.closest_rule(${looking_for}) as fact',
  aidb.tool_params(aidb.tool_param('looking_for', 'TEXT', 'What to look for, in a few words.'))) \g /dev/null
select aidb.create_sql_tool('search_manual', 'Search the machine manual (cleaning, lights, error codes, leaks) by meaning. Returns the two closest lines.',
  'select fact from public.manual_lines(${looking_for}) fact',
  aidb.tool_params(aidb.tool_param('looking_for', 'TEXT', 'What to look for, in a few words.'))) \g /dev/null

-- create_agent returns a row only if something is wrong
select error from aidb.create_agent(
  name => 'repair_agent', model => 'writer', purpose => 'repair_help',
  tools => array['find_order', 'search_rules', 'search_manual'], max_iterations => 8, timeout => 280,
  instructions => 'You help customers of a coffee machine shop. Use the tools to find the facts. '
    'If a result does not answer the question, search again with other words. '
    'Answer in at most 40 words, using only what the tools returned.');
\endif
-- Every time: a repeat of step 2 makes these two tables again, without the rights on them.
grant select on manual_chunks, manual_kb to manual_searcher;
\set agent repair_agent
\set question 'I am Anna. My machine leaks. Is my repair free?'
\ir ask-agent.sql
