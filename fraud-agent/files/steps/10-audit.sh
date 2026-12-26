#!/bin/sh
# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
# What did the agent do, and which right does it not need?
. /steps/lib.sh
need_agent
# Run again: give the right back that this step takes away.
sql -c "grant select on customer_contacts to fraud_reader"

echo "Every SQL call of an agent, newest first:"
show -c "select to_char(span_start_time, 'HH24:MI:SS') as time, agent_name as agent, decision_principal as asked_by, decision_agent_role as ran_as,
    decision_status as decision, array_to_string(decision_relations, ', ') as tables
  from aidb_otel.traces where span_name = 'purpose_decision' and source = 'internal' order by id desc limit 12"

echo "Tables the agent may read but never did (pgaa.* belong to PGAA, which reads them for every lake query):"
sql -f /sql/6-unused.sql | tee /tmp/unused
found=$(grep '^public' /tmp/unused | tr '\n' ' ' | sed 's/ $//')
[ "$found" = public.customer_contacts ] || fail "expected only customer_contacts, got: ${found:-nothing}. Run steps 4, 5 and 6 first, in this order"

echo
echo "revoke select on customer_contacts from fraud_reader"
sql -c "revoke select on customer_contacts from fraud_reader"
if error=$(sql -c "set role fraud_reader" -c "select phone from customer_contacts limit 1" 2>&1); then fail "the agent's role can still read it"; fi
echo "The same role, asked again: $error" | head -n 1
echo "Left on the list: $(sql -f /sql/6-unused.sql | grep '^public' || echo nothing)"
echo "::result unused_table=${found#public.}"
echo "::result decisions=$(sql -c "select count(*) from aidb_otel.traces where span_name = 'purpose_decision' and source = 'internal'")"
echo "::result refused=$(sql -c "select count(*) from aidb_otel.traces where span_name = 'purpose_decision' and source = 'internal' and decision_status = 'denied'")"
