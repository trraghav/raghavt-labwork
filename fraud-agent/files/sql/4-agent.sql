-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- 1. What the agent may read: one role, without a login. card_vault is not on the list.
create role fraud_reader nologin;
grant select on customers, payments, payments_lake, alerts, customer_contacts to fraud_reader;
grant usage on schema aidb to fraud_reader;
grant execute on function aidb.run_sql_query(text) to fraud_reader;
grant execute on function search_policy, search_past_cases, find_tables to fraud_reader;

-- 2. The analyst who asks, and the purpose: whoever asks this agent, its SQL runs as fraud_reader.
create role analyst login password 'demo-analyst';
grant aidb_users, fraud_reader to analyst;
select aidb.create_purpose('fraud_investigation', 'fraud_reader', 'Read what an investigation needs, and nothing else');

-- 3. The tools. Each is a stored query with a parameter; the model fills in the parameter, never the SQL.
--    The query counts and writes the fact as a sentence, so that a small model only has to copy it.
select aidb.create_sql_tool('find_card',
  'The card of a customer: internal card id, home city, card status, reason of the alert.',
  $$select format('Card id %s of %s, home city %s, is %s.', c.card_id, c.name, c.home_city, c.card_status)
      || coalesce(format(' Reason of the alert: %s.', a.reason), ' It has no alert.') as fact
    from customers c left join alerts a using (card_id) where lower(c.name) = lower(${customer_name})$$,
  aidb.tool_params(aidb.tool_param('customer_name', 'TEXT', 'Name of the customer.')));
select aidb.create_sql_tool('alert_payments',
  'The payments that raised the alert, in order of time.',
  $$select format('%s: %s payment(s) in %s, %s, together %s rupees.', to_char(min(p.paid_at), 'HH24:MI')
      || case when count(*) > 1 then to_char(max(p.paid_at), '" to "HH24:MI') else '' end, count(*), p.city, p.country, sum(p.amount)) as fact
    from customers c join alerts a using (card_id)
    join payments p on p.card_id = c.card_id and p.paid_at between a.started_at and a.ended_at
    where lower(c.name) = lower(${customer_name}) group by p.city, p.country order by min(p.paid_at)$$,
  aidb.tool_params(aidb.tool_param('customer_name', 'TEXT', 'Name of the customer.')));
-- Claude Code wrote this one, with EDB's Agent Skill for AIDB.
SELECT aidb.create_sql_tool(
    name          => 'history_before_alert',
    description   => 'The three years before the alert: how often the card paid in each country of the alert.',
    sql_statement => $sql$
        WITH alert AS (
            SELECT a.card_id, a.started_at, a.ended_at
            FROM customers c
            JOIN alerts a ON a.card_id = c.card_id
            WHERE lower(c.name) = lower(${customer_name}::text)
            ORDER BY a.started_at DESC
            LIMIT 1
        ),
        alert_countries AS (
            SELECT DISTINCT al.card_id, al.started_at, p.country
            FROM alert al
            JOIN payments p
              ON p.card_id = al.card_id
             AND p.paid_at >= al.started_at
             AND p.paid_at <= coalesce(al.ended_at, 'infinity')
            WHERE p.country IS NOT NULL
        ),
        history AS (
            SELECT ac.country,
                   count(l.paid_at) AS n,
                   to_char(min(l.paid_at), 'YYYY-MM-DD') AS first_day,
                   to_char(max(l.paid_at), 'YYYY-MM-DD') AS last_day
            FROM alert_countries ac
            LEFT JOIN payments_lake l
              ON l.card_id = ac.card_id
             AND l.country = ac.country
             AND l.paid_at >= ac.started_at - interval '3 years'
             AND l.paid_at < ac.started_at
            GROUP BY ac.country
        )
        SELECT CASE
                   WHEN n = 0 THEN
                       format('Before the alert the card never paid in %s.', country)
                   WHEN n = 1 THEN
                       format('Before the alert the card paid 1 time in %s, on %s.', country, first_day)
                   ELSE
                       format('Before the alert the card paid %s times in %s, from %s to %s.',
                              n, country, first_day, last_day)
               END AS fact
        FROM history
        ORDER BY country
    $sql$,
    params        => aidb.tool_params(
        aidb.tool_param('customer_name', 'text', 'The name of the customer, in upper or lower case')
    ),
    read_only     => true
);
select aidb.create_sql_tool('search_policy',
  'Search the card fraud policy of the bank.',
  'select policy_text from public.search_policy(${question})',
  aidb.tool_params(aidb.tool_param('question', 'TEXT', 'What you want to know from the policy.')));
-- The search text comes from what is measured, not from the model: it asks for all tools at once, before it has
-- seen the history, and would have to guess. No city names: the search would prefer a case from the same city.
select aidb.create_sql_tool('search_past_cases',
  'The closed case of another customer that is most like this one.',
  $$with alert as (
      select a.* from customers c join alerts a using (card_id) where lower(c.name) = lower(${customer_name})
    ), used as (
      select p.country, min(p.paid_at) as first_at from payments p
      join alert a on p.card_id = a.card_id and p.paid_at between a.started_at and a.ended_at group by p.country
    ), pair as (
      select s.country, round(extract(epoch from s.first_at - f.first_at) / 60) as minutes
      from (select * from used order by first_at limit 1) f, (select * from used order by first_at offset 1 limit 1) s
    ), history as (
      select count(*) as n, round(extract(epoch from max(l.paid_at) - min(l.paid_at)) / 86400 / 30.4) as months
      from payments_lake l join alert a on l.card_id = a.card_id
        and l.paid_at >= a.started_at - interval '3 years' and l.paid_at < a.started_at
      join pair on l.country = pair.country
    ), measured as (
      select format('Card paid in two countries %s minutes apart. ', minutes) || case when n = 0
        then 'No earlier payment in the second country.'
        else format('%s earlier payments in the second country, over %s months.', n, months) end as description
      from pair, history
    )
    select format('Case %s. %s', f.case_id, f.summary) as fact
    from measured, public.search_past_cases(measured.description) f limit 1$$,
  aidb.tool_params(aidb.tool_param('customer_name', 'TEXT', 'Name of the customer.')));
select aidb.create_sql_tool('find_tables',
  'Find the tables that hold something the other tools do not return, with their columns.',
  'select table_name, columns, meaning from public.find_tables(${looking_for})',
  aidb.tool_params(aidb.tool_param('looking_for', 'TEXT', 'What you look for, in a few words.')));

-- 4. A tool of another system: the travel desk speaks MCP. The purpose rules do not cover it, because
--    the call leaves the database.
select aidb.import_mcp_tools(name => 'travel_desk', url => 'http://travel:8000/mcp');

-- 5. The agent.
select error from aidb.create_agent(
  name           => 'fraud_agent',
  model          => 'fraud_llm',
  purpose        => 'fraud_investigation',
  tools          => array['find_card', 'alert_payments', 'history_before_alert', 'travel_notice',
                          'search_policy', 'search_past_cases', 'find_tables', 'run_sql_query'],
  max_iterations => 10,
  timeout        => 900,
  instructions   => $$You help a fraud analyst at a bank. You collect facts with tools and draft the case. The analyst decides: you never block or unblock a card.

To investigate a card, call these six tools together in one turn: find_card, alert_payments, history_before_alert, travel_notice, search_policy, search_past_cases. Then answer in this form, in this order, whatever the question was:
Evidence: every fact of find_card, alert_payments, history_before_alert and travel_notice, copied word for word, one line each
Closest past case: the fact of search_past_cases, copied word for word
Policy check: the classes of the policy in their order, one line for each condition of a class: the condition in the words of the policy, then the fact that decides it, then "met" or "not met"
Verdict: the first class whose conditions are all met
Next step: what the policy asks the analyst to do for this class

The six tools are only for an investigation. For every other question, whatever it asks for, work in two steps: first call find_tables to find the table that holds it, then call run_sql_query with one query on that table, and report what came back. Do not decide yourself what may be read: Postgres checks every query. If it refuses one, do not try another: say that it was refused.

Use only facts that a tool returned, and do not add to them. If no tool returned what was asked for, say so.$$);
