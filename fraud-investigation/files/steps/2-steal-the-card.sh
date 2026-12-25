#!/bin/sh
# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
# Five payments in ten minutes, and how long they take to reach the copy.
. /steps/lib.sh
need_copy

# Run again: take back the last theft, and let the copy follow. An UPDATE or DELETE reaches it too.
sql -c "delete from payments where note = 'theft'" -c "update customers set card_status = 'active' where card_id = $CARD"
wait_for 40 "the last theft to leave the copy" "select count(*) = 0 from payments_lake where note = 'theft'"

sql -c "insert into payments (card_id, paid_at, amount, city, country, merchant, note) values
  ($CARD, now() - interval '10 minutes',   42.00, 'Mumbai',    'IN', 'tea stall',   'theft'),
  ($CARD, now() - interval '8 minutes',   980.00, 'Singapore', 'SG', 'electronics', 'theft'),
  ($CARD, now() - interval '6 minutes',  1450.00, 'Singapore', 'SG', 'electronics', 'theft'),
  ($CARD, now() - interval '3 minutes',  1720.00, 'Singapore', 'SG', 'jewellery',   'theft'),
  ($CARD, now(),                         1990.00, 'Singapore', 'SG', 'jewellery',   'theft')"
start=$(now_ms)
wait_for 40 "the five payments in the copy" "select count(*) = 5 from payments_lake where note = 'theft'"
seconds=$(seconds_since "$start")

echo "read from the lake, $seconds seconds after the commit:"
show -c "select to_char(paid_at, 'HH24:MI') as paid_at, city, amount, merchant from payments_lake where note = 'theft' order by payment_id"
echo "::result seconds_to_lake=$seconds"
