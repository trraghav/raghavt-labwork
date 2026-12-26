#!/bin/sh
# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
# Describe the tables, and make the descriptions searchable.
. /steps/lib.sh

[ "$(sql -c "select to_regprocedure('search_policy(text)') is not null")" = t ] || fail "run step 2 first"
if [ "$(sql -c "select to_regprocedure('find_tables(text)') is not null")" = t ]; then
  start_over
  build 2-search
fi
build 3-context
echo "Which table holds the phone number of a customer?"
show -c "select * from find_tables('phone number of the customer')"
[ "$(sql -c "select table_name from find_tables('phone number of the customer') limit 1")" = customer_contacts ] || fail "the wrong table came first"
