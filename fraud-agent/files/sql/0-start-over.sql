-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- Takes away what the steps build, so that they can run again. The data, the model and the decision log stay.
do $$
declare thing text;
begin
  if exists (select from aidb.agents a where a.name = 'fraud_agent') then
    perform aidb.delete_agent('fraud_agent', force => true);
  end if;
  foreach thing in array array['find_card', 'alert_payments', 'history_before_alert', 'search_policy',
                              'search_past_cases', 'find_tables', 'travel_desk'] loop
    perform aidb.delete_tool(thing, if_exists => true);
  end loop;
  if exists (select from aidb.purpose_registry p where p.name = 'fraud_investigation' and p.deleted_at is null) then
    perform aidb.delete_purpose('fraud_investigation');
  end if;
  if exists (select from aidb.list_semantic_kbs() k where k.name = 'bank_schema') then
    perform aidb.delete_semantic_kb('bank_schema');
  end if;
  foreach thing in array array['public.policy_kb', 'public.past_cases_kb'] loop
    if exists (select from aidb.knowledge_bases k where k.name = thing) then perform aidb.delete_knowledge_base(thing); end if;
  end loop;
end $$;
drop function if exists search_policy, search_past_cases, find_tables;
drop table if exists policy_text;
do $$
declare thing text;
begin
  foreach thing in array array['analyst', 'claude_reader', 'fraud_reader', 'kb_search'] loop
    if exists (select from pg_roles where rolname = thing) then
      execute format('drop owned by %I', thing);
      execute format('drop role %I', thing);
    end if;
  end loop;
end $$;
