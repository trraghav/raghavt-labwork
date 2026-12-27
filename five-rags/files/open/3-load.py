# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.

"""Before anyone asks: cut the manual into chunks, turn them into numbers, save both."""
from lib import connect, load

db = connect()
load(db)
print("chunks saved, each with 384 numbers. The first three numbers of each:")
for body, numbers in db.execute("select body, numbers::real[] from chunks where source = 'manual' order by id"):
    print(f"  {body:52} {[round(n, 4) for n in numbers[:3]]}")
