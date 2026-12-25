#!/bin/sh
# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
# Copy the payments to the lake and keep following them.
. /steps/lib.sh

# Run again: start over, so the copy is measured again.
if copy_is_on; then
  sql -c "alter table payments reset (pgaa.replicate)"
  wait_for 30 "the old copy to stop" "select count(*) = 0 from pgaa.replicated_table_status where relation = 'payments'"
fi

echo "alter table payments set (pgaa.replicate = true, pgaa.storage_location = 'lake', pgaa.format = 'iceberg')"
start=$(now_ms)
# purge_data_if_exists replaces what an earlier run left in the lake.
sql -c "set client_min_messages = warning" -c "alter table payments set (pgaa.replicate = true,
  pgaa.storage_location = 'lake', pgaa.format = 'iceberg', pgaa.purge_data_if_exists = true)"
wait_for 90 "the old rows to be copied" \
  "select state = 'streaming' from pgaa.replicated_table_status where relation = 'payments'"
echo "copied in $(seconds_since "$start") seconds"

# A second table that points at the copy. It has no rows of its own.
sql -c "set client_min_messages = warning" -c "drop table if exists payments_lake" -c "create table payments_lake () using pgaa with (
  pgaa.format = 'iceberg', pgaa.storage_location = 'lake', pgaa.path = 'public.payments')"

echo
show -c "select relation, format, state, lag_bytes from pgaa.replicated_table_status"
show -c "select 'Postgres' as stored_in, count(*) as payments, sum(amount) as total from payments
  union all select 'lake', count(*), sum(amount) from payments_lake"

live=$(sql -c "select count(*), sum(amount) from payments")
copy=$(sql -c "select count(*), sum(amount) from payments_lake")
[ "$live" = "$copy" ] || fail "the copy differs: $live in Postgres, $copy in the lake"
echo "::result rows_copied=${copy%%|*}"
