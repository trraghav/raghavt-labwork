# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.

"""Multimodal RAG: the question is a photo and a written text. CLIP turns pictures into numbers, pgvector finds the
closest one, and the LLM gets the written question and the text saved next to that picture. It never sees the photo."""
import io
from pathlib import Path
from fastembed import ImageEmbedding
from PIL import Image
from lib import ask, connect

db = connect()
clip = ImageEmbedding("Qdrant/clip-ViT-B-32-vision", specific_model_path="/work/models/clip")


def picture_to_numbers(data):
    return str(next(iter(clip.embed([Image.open(io.BytesIO(data)).convert("RGB")]))).tolist())


db.execute("""drop table if exists picture_numbers;
              create table picture_numbers (id int primary key references pictures, numbers vector(512) not null)""")
for number, data in db.execute("select id, picture from pictures order by id").fetchall():
    db.execute("insert into picture_numbers values (%s, %s::vector)", (number, picture_to_numbers(data)))

photo = Path("/lab/data/pictures/customer-red-light.png")
question = "What does this light mean?"
print(f"question: the photo {photo.name}, and: {question}")
print("find: the closest pictures of the manual")
rows = db.execute("""
    select name, meaning, round((numbers <=> %(q)s::vector)::numeric, 4)
    from picture_numbers join pictures using (id) order by numbers <=> %(q)s::vector limit 4""",
    {"q": picture_to_numbers(photo.read_bytes())}).fetchall()
for name, meaning, distance in rows:
    print(f"  {distance}  {name:22} {meaning or '-'}")
print("add and write:")
answer = ask(f"Answer in one short sentence, using only this text: {rows[0][1]} Question: {question}")
print("  answer:", answer)
print("::result open_picture=" + answer)
