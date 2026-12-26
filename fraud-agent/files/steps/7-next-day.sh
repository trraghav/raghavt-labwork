#!/bin/sh
# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
# A new session starts with the note that ended the last one.
. /steps/lib.sh
need_agent

# The application asks AIDB for the note and gives it to the agent. The agent cannot pick its own history.
note=$(sql -U analyst <<'SQL'
select prev_handoff->>'notes' from aidb_memory.session_start('pg_agents', 'analyst',
  (select id::text from aidb.agents where name = 'fraud_agent'), gen_random_uuid()::text);
SQL
)
[ -n "$note" ] || fail "there is no note from an earlier session: run step 5 first"
echo "From the last session: $note"
echo
ask "Note from my last session: $note Answer from this note only, without tools: what is still open for Asha?"
case $(tr 'A-Z' 'a-z' < /tmp/answer) in *statement*) carried=yes ;; *) carried=no ;; esac
echo "::result note_carried_over=$carried"
