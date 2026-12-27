# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
#
# First start: create the database and load the shop. Then run Postgres as the main process of the container.
set -eu

if [ ! -s "$PGDATA/PG_VERSION" ]; then
  initdb -U postgres --auth=trust --encoding=UTF8 --locale=C.UTF-8 > /dev/null
  cat /lab/edb/postgres.conf >> "$PGDATA/postgresql.conf"
  # Without a network address, so nothing can take the half-loaded database for a ready one.
  pg_ctl -s -w -o "-c listen_addresses=''" start
  export PGHOST=/var/run/postgresql
  psql -X -q -v ON_ERROR_STOP=1 -d postgres -c 'create database shop'
  psql -X -q -v ON_ERROR_STOP=1 -f /lab/data/shop.sql
  pg_ctl -s -w -m fast stop
fi
exec postgres
