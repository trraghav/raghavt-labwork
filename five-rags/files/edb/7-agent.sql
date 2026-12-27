-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- Agentic RAG: the LLM decides where to look, and whether it has enough. The agent is made in SQL and runs inside Postgres.
\pset footer off
\set QUIET on
set client_min_messages = error;

-- Start over, so that this file can run again.
do $$
declare thing text;
begin
  if exists (select from aidb.agents where name = 'repair_agent') then perform aidb.delete_agent('repair_agent', force => true); end if;
  perform aidb.delete_tool('find_order', if_exists => true), aidb.delete_tool('search_rules', if_exists => true);
  if exists (select from aidb.purpose_registry where name = 'repair_help' and deleted_at is null) then
    perform aidb.delete_purpose('repair_help');
  end if;
  foreach thing in array array['shop_reader', 'rules_searcher'] loop
    if exists (select from pg_roles where rolname = thing) then
      execute format('drop owned by %I', thing);
      execute format('drop role %I', thing);
    end if;
  end loop;
end $$;

-- What the agent may read: the orders and the rules, nothing else. Searching needs AIDB's own tables, so one function does it.
create role shop_reader nologin;
grant usage on schema aidb to shop_reader;
grant select on orders to shop_reader;
create role rules_searcher nologin;
grant aidb_users to rules_searcher;
grant select on rules, rules_kb to rules_searcher;
create function closest_rule(looking_for text) returns text
language sql security definer set search_path = pg_catalog, public, pg_temp as
$$ select rules.body from aidb.retrieve_key('public.rules_kb', looking_for, 1) r join public.rules on rules.id::text = r.key $$;
alter function closest_rule owner to rules_searcher;
revoke execute on function closest_rule from public;
grant execute on function closest_rule to shop_reader;
select aidb.create_purpose('repair_help', 'shop_reader', 'Read orders and shop rules, nothing else') \g /dev/null

-- Two tools: stored queries. The LLM fills in the parameter, never the SQL.
select aidb.create_sql_tool('find_order', 'Find what a customer bought and how many months ago.',
  $$select format('%s, bought on %s, %s months ago', item, bought,
                  extract(year from age(bought)) * 12 + extract(month from age(bought))) as fact
    from public.orders where lower(customer) = lower(${customer})$$,
  aidb.tool_params(aidb.tool_param('customer', 'TEXT', 'First name of the customer.'))) \g /dev/null
select aidb.create_sql_tool('search_rules', 'Search the shop rules by meaning. Returns the closest rule.',
  'select public.closest_rule(${looking_for}) as fact',
  aidb.tool_params(aidb.tool_param('looking_for', 'TEXT', 'What to look for, in a few words.'))) \g /dev/null

-- It returns a row only if something is wrong.
select count(*) as errors, string_agg(error, ', ') as error from aidb.create_agent(
  name => 'repair_agent', model => 'writer', purpose => 'repair_help', tools => array['find_order', 'search_rules'],
  max_iterations => 8, timeout => 280,
  instructions => 'You help customers of a coffee machine shop. Use the tools to find the facts. '
    'If a result does not answer the question, search again with other words. '
    'Answer in at most 25 words, using only what the tools returned.') \gset
select :errors > 0 as failed \gset
\if :failed
  \echo :error
  select 1 / 0 as the_agent_was_not_created;
\endif

\echo question: I am Anna. My machine leaks. Is the repair free?
select coalesce(error, message) as answer, conversation_id
from aidb.agent_converse('repair_agent', 'I am Anna. My machine leaks. Is the repair free?') \gset
\echo what the LLM called, from the log that AIDB keeps in Postgres
select request_payload->>'tool_name' as tool, request_payload->>'arguments' as arguments
from aidb_internal.action_log where conversation_id = :'conversation_id' and action_type = 'tool_call' order by created_at;
\echo answer: :answer
\echo ::result edb_agent=:answer
