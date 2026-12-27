# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.

"""Agentic RAG: the LLM decides where to look, and whether it has enough. LangGraph runs the loop, outside Postgres."""
import os
import uuid
from langchain_core.messages import SystemMessage
from langchain_core.tools import tool
from langchain_openai import ChatOpenAI
from langgraph.checkpoint.postgres import PostgresSaver
from langgraph.graph import START, MessagesState, StateGraph
from langgraph.prebuilt import ToolNode, tools_condition
from lib import connect, search

db = connect()


@tool
def find_order(customer: str) -> str:
    """Find what a customer bought and how many months ago. customer: First name of the customer."""
    row = db.execute("""
        select format('%%s, bought on %%s, %%s months ago', item, bought,
                      extract(year from age(bought)) * 12 + extract(month from age(bought)))
        from orders where lower(customer) = lower(%s)""", (customer,)).fetchone()
    return row[0] if row else "no order found"


@tool
def search_rules(looking_for: str) -> str:
    """Search the shop rules by meaning. Returns the closest rule. looking_for: What to look for, in a few words."""
    return search(db, looking_for, "rules", 1)[0][0]


tools = [find_order, search_rules]
llm = ChatOpenAI(base_url=os.environ["MODELS_URL"] + "/v1", api_key="not-needed", model="writer",
                 temperature=0, max_tokens=600).bind_tools(tools)
rules = SystemMessage("You help customers of a coffee machine shop. Use the tools to find the facts. "
                      "If a result does not answer the question, search again with other words. "
                      "Answer in at most 25 words, using only what the tools returned.")

graph = StateGraph(MessagesState)
graph.add_node("llm", lambda state: {"messages": [llm.invoke([rules] + state["messages"])]})
graph.add_node("tools", ToolNode(tools))
graph.add_edge(START, "llm")
graph.add_conditional_edges("llm", tools_condition)  # it asks for a tool: run it. It does not: the answer is ready.
graph.add_edge("tools", "llm")

question = "I am Anna. My machine leaks. Is the repair free?"
print("question:", question)
with PostgresSaver.from_conn_string("") as saver:  # the PG... variables again
    saver.setup()
    thread = {"thread_id": str(uuid.uuid4())}
    result = graph.compile(checkpointer=saver).invoke(
        {"messages": [("user", question)]}, {"configurable": thread, "recursion_limit": 20})
for message in result["messages"]:
    for call in getattr(message, "tool_calls", None) or []:
        print(f"  the LLM calls {call['name']} {call['args']}")
    if message.type == "tool":
        print(f"    {message.name} returns: {message.content}")
answer = result["messages"][-1].content
print("  answer:", answer)
saved = db.execute("select count(*) from checkpoints where thread_id = %s", (thread["thread_id"],)).fetchone()[0]
print("  steps saved in Postgres:", saved)
print("::result open_agent=" + answer)
