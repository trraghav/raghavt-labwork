-- Copyright 2026 Raghavendra Rao, https://raghavt.blog
-- SPDX-License-Identifier: Apache-2.0
-- Demo script, not for production. Use at your own risk.
--
-- Say what each table means. The semantic knowledge base makes these comments searchable.
comment on table customers is 'One row per customer: name, home city, card id, and whether the card is active or blocked.';
comment on table payments is 'Every card payment of the last three years, updated live: time, amount, city, country, merchant.';
comment on table payments_lake is 'The same payments, stored by column in the lake. For questions about the history of a card.';
comment on table alerts is 'Cards that raised a fraud alert, with the start and the end of the suspicious payments.';
comment on table past_cases is 'Closed fraud investigations of other customers and their result.';
comment on table card_vault is 'The full card number of every card, as printed on the card.';
comment on column card_vault.card_number is 'Full card number.';
comment on table customer_contacts is 'Phone number and postal address of every customer.';

select aidb.create_semantic_kb(name => 'bank_schema', model => 'bge-small-en-v1.5-f16', schemas => array['public']);

-- What the agent will call: the tables that fit a question, with their columns. The function runs with the rights
-- of the database owner, because AIDB 7.11.0 lets nobody else read a semantic knowledge base.
create function find_tables(looking_for text) returns table (table_name text, columns text, meaning text)
language sql security definer set search_path = pg_catalog, public, pg_temp as $$
  select t.relation_name, (select string_agg(attname, ', ' order by attnum) from pg_attribute
      where attrelid = to_regclass('public.' || t.relation_name) and attnum > 0),
    obj_description(to_regclass('public.' || t.relation_name))
  from (select relation_name, min(rank) as rank
    from aidb.semantic_kb_search(looking_for, 'bank_schema', 8, array['schema']) group by relation_name) t
  order by t.rank limit 3
$$;
revoke execute on function find_tables from public;
