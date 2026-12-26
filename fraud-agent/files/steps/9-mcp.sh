#!/bin/sh
# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
# Programs outside reach the agent through MCP. Two logins, two sets of rights.
. /steps/lib.sh
need_agent

if [ "$(sql -c "select count(*) from aidb_endpoint.external_agents where name = 'claude_code'")" = 0 ]; then
  build 5-mcp
elif [ "$(sql -c "select count(*) from pg_roles where rolname = 'claude_reader'")" = 0 ]; then
  # Run again after the agent was rebuilt: AIDB remembers the name, so the registration is confirmed, not created.
  sed '$d' /sql/5-mcp.sql | psql -X -q -At -v ON_ERROR_STOP=1 > /dev/null
  sql -c "select aidb.update_external_agent('claude_code')" > /dev/null
fi

# mcp <login> <password> <method> <parameters>: one MCP call, the way Claude Code makes it
mcp() {
  printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"lab","version":"1"}}}' \
    '{"jsonrpc":"2.0","method":"notifications/initialized"}' "{\"jsonrpc\":\"2.0\",\"id\":2,\"method\":\"$3\",\"params\":$4}" |
    python3 /steps/mcp.py "$1" "$2" | tail -n 1
}
tools() { mcp "$1" "$2" tools/list '{}' | python3 -c 'import json, sys; print(", ".join(t["name"] for t in json.load(sys.stdin)["result"]["tools"]))'; }
text() { python3 -c 'import json, sys; print(json.load(sys.stdin)["result"]["content"][0]["text"])'; }
query() { mcp claude_reader demo-reader tools/call "{\"name\":\"run_sql_query\",\"arguments\":{\"query\":\"$1\"}}" | text; }

echo "analyst sees:       $(tools analyst demo-analyst)"
echo "claude_reader sees: $(tools claude_reader demo-reader)"
echo
echo "claude_reader counts the blocked cards:"
query "select count(*) as blocked from customers where card_status = 'blocked'"
echo
echo "claude_reader asks for a card number:"
query "select card_number from card_vault where card_id = 1001"
echo
echo "The analyst's Claude Code asks the agent (two to three minutes):"
working
mcp analyst demo-analyst tools/call '{"name":"fraud_agent","arguments":{"prompt":"Was Asha'"'"'s card theft?"}}' | text |
  python3 -c 'import json, sys; print(json.load(sys.stdin)["answer"])' > /tmp/answer
finished
cat /tmp/answer
echo "::result asha_over_mcp=$(verdict)"
