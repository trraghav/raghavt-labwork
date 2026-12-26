-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- The tables that the agent's role may read, but that no query of the agent has touched.
-- A query with a mistake in it, such as a wrong column, leaves no list of its tables. AIDB then answers
-- "incomplete_evidence" for the whole time window, so the window ends before the first such query.
with agent as (select id from aidb.agents where name = 'fraud_agent'),
  complete as (select coalesce(min(span_start_time), now()) as until from aidb_otel.traces, agent
    where agent_id = agent.id::text and decision_status = 'allowed' and decision_relations is null)
select unnest(case when reason is null then objects else array[reason] end) as unused
from agent, complete, aidb_otel.read_unused_permissions(agent.id, now() - interval '7 days', until);
