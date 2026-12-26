#!/bin/sh
# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
# Make the policy PDF and the closed cases searchable by meaning.
. /steps/lib.sh

start_over
echo "In MinIO:"
show -c "select key as file, size as bytes from policy_files"
build 2-search
show -c "select name as knowledge_base, model_name as embedding_model, vector_index->>'type' as index,
  (select count(*) from policy_kb) as policy_pieces, (select count(*) from past_cases_kb) as cases
  from aidb.knowledge_bases where name = 'public.policy_kb'"
echo "Which rule is about a relative who uses the card? The nearest piece of the PDF:"
show -At -c "select policy_text from search_policy('a relative uses the card') limit 1"
echo
echo "Closed cases that look like Asha's:"
show -c "select * from search_past_cases('Card paid in two countries 2 minutes apart. No earlier payment in the second country.')"
echo "::result knowledge_pieces=$(sql -c "select (select count(*) from policy_kb) + (select count(*) from past_cases_kb)")"
