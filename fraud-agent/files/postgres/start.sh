# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
#
# First start: create the database, load the payments, then run Postgres as the container's main process.
set -eu

if [ ! -s "$PGDATA/PG_VERSION" ]; then
  initdb -U postgres --auth=trust --encoding=UTF8 --locale=C.UTF-8 >/dev/null
  cat /postgres/lab.conf >> "$PGDATA/postgresql.conf"
  cp /postgres/pg_hba.conf "$PGDATA/pg_hba.conf"
  # Without a network address, so nothing can take the half-loaded database for a ready one.
  pg_ctl -s -w -o "-c listen_addresses='' -c edb.endpoints_enabled=off" start
  psql -X -q -v ON_ERROR_STOP=1 -U postgres -c 'create database bank'
  psql -X -q -v ON_ERROR_STOP=1 -U postgres -d bank -f /postgres/seed.sql
  psql -X -q -v ON_ERROR_STOP=1 -U postgres -d bank -c 'alter database bank set aidb.otel_collector_enabled = on'
  pg_ctl -s -w -m fast stop
fi

# AIDB forgets the tools of an MCP server after 60 minutes, and then the agent fails. Ask the travel desk again in time.
# With pg_cron this would be a job in the database.
(while sleep 1800; do
  psql -X -q -h 127.0.0.1 -U postgres -d bank -v ON_ERROR_STOP=1 -c "select aidb.refresh_mcp_tools('travel_desk')" || true
done) >/dev/null 2>&1 &
exec postgres
