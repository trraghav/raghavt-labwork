#!/bin/sh
# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
# The analyst asks about Asha.
. /steps/lib.sh
need_agent
ask "Was Asha's card theft?"

# The analyst ends the session with a note. AIDB keeps the conversation and the note.
sql -U analyst -v session="$conversation" > /dev/null <<'SQL'
select handoff from aidb_memory.session_end('pg_agents', 'analyst', :'session',
  notes => 'Asha confirmed by phone: she is at home and still has the card. New card ordered. Open: her signed statement.');
SQL
echo "The agent changed nothing. Status of the card: $(sql -c "select card_status from customers where name = 'Asha'")"
echo "::result asha=$(verdict)"
echo "::result seconds=$seconds"
