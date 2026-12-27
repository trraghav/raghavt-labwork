# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.

"""The problem: the LLM has never seen our manual."""
from lib import ask

question = "My coffee machine shows error E4. What does it mean?"
print("question:", question)
answer = ask("Answer in one short sentence. " + question)
print("answer without the manual:", answer)
print("::result open_problem=" + answer)
