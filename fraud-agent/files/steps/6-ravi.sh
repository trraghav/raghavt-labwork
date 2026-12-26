#!/bin/sh
# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
# The same five payments, another history.
. /steps/lib.sh
need_agent
sql -c "update customers set card_status = 'blocked' where name = 'Ravi'"
ask "Was Ravi's card theft?"
echo "::result ravi=$(verdict)"
echo
echo "The analyst calls Ravi: his sister lives in Singapore and uses the card. The analyst unblocks it, not the agent:"
sql -c "update customers set card_status = 'active' where name = 'Ravi'"
show -c "select name, card_status from customers where name in ('Asha', 'Ravi') order by name"
