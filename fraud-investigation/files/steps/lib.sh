# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
#
# Shared by the steps.
set -eu

export PGHOST=127.0.0.1 PGUSER=postgres PGDATABASE=bank
sql() { psql -X -q -At -v ON_ERROR_STOP=1 "$@"; }
show() { psql -X -q -v ON_ERROR_STOP=1 -P footer=off "$@"; }
fail() { echo "FAILED: $*" >&2; exit 1; }
now_ms() { date +%s%3N; }
seconds_since() { awk "BEGIN { printf \"%.${2:-1}f\", ($(now_ms) - $1) / 1000 }"; }

# wait_for <seconds> <what> <SQL that returns t when done>
wait_for() {
  deadline=$(($(date +%s) + $1))
  until [ "$(sql -c "$3")" = t ]; do
    [ "$(date +%s)" -lt "$deadline" ] || fail "gave up after $1 seconds waiting for: $2"
    sleep 0.1
  done
}

copy_is_on() { [ "$(sql -c "select count(*) from pgaa.replicated_table_status where relation = 'payments'")" = 1 ]; }
need_copy() { copy_is_on || fail "the copy is off: run step 1 first"; }

CARD=1001
