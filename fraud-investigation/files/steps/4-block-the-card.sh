#!/bin/sh
# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
# Join the history in the lake with the live customer, and act on it.
. /steps/lib.sh
need_copy

who="select c.name, c.home_city, c.card_status, p.city as paid_in, count(*) as payments,
    max(p.amount) as largest, max(p.paid_at)::timestamp(0) as last_paid
  from payments_lake p join customers c using (card_id)
  where p.card_id = $CARD group by 1, 2, 3, 4 order by payments desc"

sql -c "update customers set card_status = 'active' where card_id = $CARD"
echo "Three years of history from the lake, the customer from Postgres:"
show -c "$who"
echo "plan: $(sql -c "explain $who" | grep -o 'Seafowl[A-Za-z]*Scan' | head -n 1)"
echo
echo "Two countries in minutes. Block it:"
sql -c "update customers set card_status = 'blocked' where card_id = $CARD"
show -c "$who"

echo "::result card_status=$(sql -c "select distinct card_status from ($who) w")"
