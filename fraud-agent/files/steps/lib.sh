# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
#
# Shared by the steps.
set -eu

export PGHOST=127.0.0.1 PGUSER=postgres PGDATABASE=bank PGOPTIONS='-c client_min_messages=error'
sql() { psql -X -q -At -v ON_ERROR_STOP=1 "$@"; }
show() { psql -X -q -v ON_ERROR_STOP=1 -P footer=off "$@"; }
fail() { echo "FAILED: $*" >&2; exit 1; }
need_agent() { [ "$(sql -c "select count(*) from aidb.agents where name = 'fraud_agent'")" = 1 ] || fail "there is no agent yet: run steps 1 to 4 first"; }

# working: says every minute that the model still works, until the step calls finished. A step that prints nothing for
# five minutes looks dead.
working() {
  (while sleep 60 > /dev/null 2>&1; do echo "... still working"; done) &
  ticker=$!
  trap 'kill "$ticker" 2> /dev/null || true' EXIT
}
finished() { kill "$ticker" 2> /dev/null || true; wait "$ticker" 2> /dev/null || true; trap - EXIT; }

# ask <question>: the analyst asks the agent. Leaves the answer in /tmp/answer and the conversation in $conversation.
ask() {
  echo "analyst: $1"
  echo "(the model reads and writes on the CPU: two to five minutes)"
  working
  start=$(date +%s)
  conversation=$(sql -U analyst -v question="$1" <<'SQL'
select message, conversation_id, coalesce(error, '') as error from aidb.agent_converse('fraud_agent', :'question') \gset
\o /tmp/answer
\qecho :message
\o /tmp/agent_error
\qecho :error
\o
\echo :conversation_id
SQL
  )
  finished
  seconds=$(($(date +%s) - start))
  error=$(cat /tmp/agent_error)
  [ -z "$error" ] || fail "the agent stopped: $error"
  echo
  cat /tmp/answer
  echo
  echo "Tools it called, in $seconds seconds:"
  show -c "select request_payload->>'tool_name' as tool, request_payload->>'arguments' as asked
    from aidb_internal.action_log where conversation_id = '$conversation' and action_type = 'tool_call' order by created_at"
}
# verdict: the class in the last answer, in lower case
verdict() { grep -i '^[*# ]*verdict' /tmp/answer | head -n 1 | tr 'A-Z' 'a-z' | grep -oE 'likely theft|likely family|unclear' | head -n 1; }
# build <file>: runs one of the SQL files that a reader can also paste
build() { psql -X -q -At -v ON_ERROR_STOP=1 -f "/sql/$1.sql" > /tmp/build.log 2>&1 || { cat /tmp/build.log >&2; exit 1; }; }
start_over() { build 0-start-over; }
