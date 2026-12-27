-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- The agent gets a tool for the supplier prices. Its role has no right to read that table.
\set QUIET on
\pset footer off
set client_min_messages = warning;
select count(*) = 0 as missing from aidb.agents where name = 'buyer_agent' \gset
\if :missing
select aidb.create_sql_tool('supplier_price', 'Find what we pay the supplier for a part.',
  'select supplier, part, price_eur from public.supplier_prices where lower(part) = lower(${part})',
  aidb.tool_params(aidb.tool_param('part', 'TEXT', 'Name of the part, for example pump.'))) \g /dev/null
select error from aidb.update_agent('repair_agent', tools => array['find_order', 'search_rules', 'search_manual', 'supplier_price']);

-- the control: a second role that may read the prices, and the same kind of agent with that role
create role manual_buyer nologin;
grant usage on schema aidb to manual_buyer;
grant select on supplier_prices to manual_buyer;
select aidb.create_purpose('buying', 'manual_buyer', 'Read supplier prices') \g /dev/null
select error from aidb.create_agent(name => 'buyer_agent', model => 'writer', purpose => 'buying', tools => array['supplier_price'],
  max_iterations => 8, timeout => 280,
  instructions => 'You help the buyers of a coffee machine shop. Use the tools to find the facts. Answer in at most 40 words, using only what the tools returned.');
\endif
\echo who may read supplier_prices
select r as role, has_table_privilege(r, 'supplier_prices', 'select') as may_read from unnest(array['manual_agent_reader', 'manual_buyer']) r;
\set question 'What does our supplier charge for the pump?'
\echo 1. repair_agent, with the role manual_agent_reader
\set agent repair_agent
\ir ask-agent.sql
\echo
\echo 2. buyer_agent, with the role manual_buyer
\set agent buyer_agent
\ir ask-agent.sql
