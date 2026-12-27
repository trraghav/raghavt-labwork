# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.

"""Hybrid RAG: search by meaning and for the exact word, then merge the two lists."""
from lib import ask, connect, question_to_numbers, rerank

db = connect()
question = "What does error E4 mean?"
print("question:", question)

# Each list gives a chunk 1 / (60 + its place). The sum decides. This is called reciprocal rank fusion.
rows = db.execute("""
    with by_meaning as (
        select id, numbers <=> %(q)s::vector as distance,
               row_number() over (order by numbers <=> %(q)s::vector) as place
        from chunks where source = 'manual'
    ), by_word as (
        select id, row_number() over (order by id) as place
        from chunks
        where source = 'manual'
          and to_tsvector('simple', body) @@ to_tsquery('simple', substring(%(question)s from '\\mE[0-9]+\\M'))
    )
    select body, round(distance::numeric, 4), by_meaning.place, by_word.place,
           round(coalesce(1.0 / (60 + by_meaning.place), 0) + coalesce(1.0 / (60 + by_word.place), 0), 5) as score
    from chunks join by_meaning using (id) left join by_word using (id)
    order by score desc limit 4""", {"q": question_to_numbers(question), "question": question}).fetchall()
print("find: place by meaning, place by the exact word E4, merged score")
for body, distance, meaning, word, score in rows:
    print(f"  {score}  meaning {meaning} ({distance})  word {word or '-'}  {body}")

print("optional: a second model checks the order again")
for score, body in rerank(question, [row[0] for row in rows]):
    print(f"  {score:6.2f}  {body}")

print("add and write:")
answer = ask(f"Answer in one short sentence, using only this text: {rows[0][0]} Question: {question}")
print("  answer:", answer)
print("::result open_hybrid=" + answer)
