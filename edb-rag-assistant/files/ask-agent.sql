-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- Used by steps 8 and 9: one conversation, then what the agent called and what came back, from the log that AIDB keeps in Postgres.
\echo question: :question
select coalesce(message, '') as message, coalesce(error, 'none') as error, conversation_id from aidb.agent_converse(:'agent', :'question') \gset
select action_type as step, coalesce(request_payload->>'tool_name' || ' ' || (request_payload->>'arguments'),
         regexp_replace(response_payload->>'error', ' \[decision_id.*', ''), response_payload->>'contents') as what
from aidb_internal.action_log where conversation_id = :'conversation_id' and action_type in ('tool_call', 'tool_response') order by created_at;
\echo answer: :message
