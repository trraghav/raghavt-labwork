#!/bin/sh
# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
# Three limits from the PGAA documentation, each seen for real.
. /steps/lib.sh
need_copy
seen=0

sql -c "set client_min_messages = warning" -c "drop table if exists no_key, late_column, late_column_lake" \
  -c "create table no_key (id int)" \
  -c "create table late_column (id int primary key, city text)" -c "insert into late_column values (1, 'Mumbai')"

echo "1. A table without a primary key:"
if error=$(sql -c "alter table no_key set (pgaa.replicate = true, pgaa.storage_location = 'lake')" 2>&1); then
  fail "PGAA took a table without a primary key"
fi
echo "   $error" | head -n 1
case $error in *"needs a primary key"*) seen=$((seen + 1)) ;; *) fail "it was refused for another reason" ;; esac

echo "2. An UPDATE on the lake table:"
before=$(sql -c "select sum(amount) from payments_lake where card_id = $CARD")
echo "   $(psql -X -At -v ON_ERROR_STOP=1 -c "update payments_lake set amount = 0 where card_id = $CARD"), and no error"
after=$(sql -c "select sum(amount) from payments_lake where card_id = $CARD")
echo "   total of the card before and after: $before and $after"
[ "$before" = "$after" ] || fail "the UPDATE changed the lake"
seen=$((seen + 1))

echo "3. A column added after the copy started:"
sql -c "set client_min_messages = warning" -c "alter table late_column set (pgaa.replicate = true,
  pgaa.storage_location = 'lake', pgaa.format = 'iceberg', pgaa.purge_data_if_exists = true)"
wait_for 30 "the small table to be copied" \
  "select state = 'streaming' from pgaa.replicated_table_status where relation = 'late_column'"
sql -c "alter table late_column add column country text" -c "insert into late_column values (2, 'Singapore', 'SG')" \
  -c "create table late_column_lake () using pgaa with (
    pgaa.format = 'iceberg', pgaa.storage_location = 'lake', pgaa.path = 'public.late_column')"
wait_for 40 "the new row in the copy" "select count(*) = 2 from late_column_lake"
columns() { sql -c "select string_agg(attname, ', ' order by attnum) from pg_attribute where attrelid = '$1'::regclass and attnum > 0"; }
echo "   Postgres has: $(columns late_column). The copy has: $(columns late_column_lake)."
[ "$(columns late_column_lake)" = "id, city" ] || fail "the new column reached the copy"
seen=$((seen + 1))
sql -c "alter table late_column reset (pgaa.replicate)"

echo "::result limits_confirmed=$seen"
