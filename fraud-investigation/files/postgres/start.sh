#!/bin/bash
# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
# First start: create the database, load the payments, then run Postgres as the container's main process.
set -eu

if [ ! -s "$PGDATA/PG_VERSION" ]; then
  initdb -U postgres --auth=trust --locale=C.UTF-8 >/dev/null
  cat /postgres/lab.conf >> "$PGDATA/postgresql.conf"
  # Without a network address, so nothing can take the half-loaded database for a ready one.
  pg_ctl -s -w -o "-c listen_addresses=''" start
  psql -X -q -v ON_ERROR_STOP=1 -U postgres -c 'create database bank'
  psql -X -q -v ON_ERROR_STOP=1 -U postgres -d bank -f /postgres/seed.sql
  pg_ctl -s -w -m fast stop
fi
exec postgres
