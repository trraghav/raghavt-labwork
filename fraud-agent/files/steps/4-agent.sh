#!/bin/sh
# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
# The role, the purpose, the tools and the agent.
. /steps/lib.sh

[ "$(sql -c "select to_regprocedure('find_tables(text)') is not null")" = t ] || fail "run steps 2 and 3 first"
if [ "$(sql -c "select count(*) from pg_roles where rolname = 'fraud_reader'")" = 1 ]; then
  start_over
  build 2-search
  build 3-context
fi
build 4-agent
show -c "select a.name as agent, a.model, a.purpose, p.role as runs_as from aidb.agents a join aidb.purpose_registry p on p.name = a.purpose"
show -c "select t.name as tool, t.description from aidb.agents a, unnest(a.tools) with ordinality u(name, n) join aidb.tools t using (name)
  where a.name = 'fraud_agent' order by u.n"
echo "One tool, called without a model:"
show -At -c "select aidb.run_tool('history_before_alert', '{\"customer_name\": \"Asha\"}')"
echo "::result tools=$(sql -c "select cardinality(tools) from aidb.agents where name = 'fraud_agent'")"
