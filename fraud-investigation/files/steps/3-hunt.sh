#!/bin/sh
# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
# The same question to the Postgres table and to the copy.
. /steps/lib.sh
need_copy
[ "$(sql -c "select count(*) from payments_lake where note = 'theft'")" = 5 ] || fail "no theft to find: run step 2 first"

hunt() {
  echo "select card_id, count(*) as jumps from (
    select card_id, country, paid_at, lag(country) over w as country_before, lag(paid_at) over w as paid_before
    from $1 window w as (partition by card_id order by paid_at)) p
  where country <> country_before and paid_at - paid_before < interval '10 minutes'
  group by card_id order by card_id"
}
# Postgres picks its index by itself, which is about three times slower here than sorting in memory.
# The comparison gives it the faster way.
FAST="set enable_indexscan = off; set work_mem = '64MB'"

# median <settings> <table>: seconds, the middle one of three runs
median() {
  for run in 1 2 3; do
    start=$(now_ms)
    sql -c "$1" -c "$(hunt "$2")" > "/tmp/hunt.$2"
    seconds_since "$start" 2
    echo
  done | sort -n | sed -n 2p
}

echo "Postgres table, stored by row"
postgres=$(median "$FAST" payments)
echo "  $postgres seconds"
echo "Lake copy, stored by column"
lake=$(median "set enable_indexscan = on" payments_lake)
echo "  $lake seconds, plan: $(sql -c "explain $(hunt payments_lake)" | grep -o 'Seafowl[A-Za-z]*Scan' | head -n 1)"

[ "$(cat /tmp/hunt.payments)" = "$(cat /tmp/hunt.payments_lake)" ] || fail "the two answers differ"
echo
echo "Cards that paid in two countries within 10 minutes, the same answer from both:"
show -c "$(hunt payments_lake)"
echo "::result postgres_seconds=$postgres"
echo "::result lake_seconds=$lake"
echo "::result cards_found=$(wc -l < /tmp/hunt.payments_lake | tr -d ' ')"
