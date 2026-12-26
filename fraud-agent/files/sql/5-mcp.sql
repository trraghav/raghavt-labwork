-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- A second way in: a program outside, here Claude Code, that wants to write its own SQL. It gets a login that
-- owns nothing. AIDB runs its queries as fraud_reader, read-only, and writes down each one.
create role claude_reader login password 'demo-reader';
grant aidb_external_agents to claude_reader with inherit true, set false, admin false;

-- AIDB refuses a login that can read any table, also through PUBLIC. PGAA gives PUBLIC two of its own tables,
-- so the right to read them moves to the role that reads the lake.
revoke all on pgaa.table_mapping, pgaa.lakehouse_table_stats_cache from public;
grant select on pgaa.table_mapping, pgaa.lakehouse_table_stats_cache to fraud_reader;

select aidb_endpoint.allow_external_role('fraud_reader');
select aidb.create_external_agent('claude_code', 'claude_reader', 'fraud_investigation');
