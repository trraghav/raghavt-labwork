# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.

"""Vector RAG: search by meaning."""
from lib import ask, connect, load, search

db = connect()
question = "My coffee tastes weak. What do I do?"
print("question:", question)

print("find: the closest chunks")
rows = search(db, question, "manual", 3)
for body, distance in rows:
    print(f"  {distance}  {body}")

print("add and write:")
found = rows[0][0]
answer = ask(f"Answer in one short sentence, using only this text: {found} Question: {question}")
print("  answer:", answer)
print("::result open_vector=" + answer)

print("\nNow the manual changes: 'use a finer grind' becomes 'use a finer grind and less water'")
db.execute("update manual set body = replace(body, 'a finer grind.', 'a finer grind and less water.')")
print("  search finds:           ", search(db, question, "manual", 1)[0][0])
load(db)
print("  after loading it again: ", search(db, question, "manual", 1)[0][0])
db.execute("update manual set body = replace(body, 'a finer grind and less water.', 'a finer grind.')")
load(db)
