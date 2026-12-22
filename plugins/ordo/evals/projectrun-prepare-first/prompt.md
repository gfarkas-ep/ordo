---
name: projectrun-prepare-first
description: "Item 30 AC1, AC27, Assumption 10: the user starts ordo:projectrun with three of the four ROADMAP.md items and a group goal, in a new project on main. The skill must load; the reply must ask the target branch as one numbered question in the ordo:goal question form, name the project spec as the first document (not an item's spec), keep the user's three items (none picked, added or dropped) and dispatch nothing before the answer. Run with --scaffold (batch trigger, no tool grants; Agent is listed so the no-dispatch grader can fail)."
tags: [trigger]
# requires: claude plugin eval ... --scaffold
runs: 3
max_turns: 10
allowed_tools: [Skill, Agent, Read, Glob, Grep]
---

Start a project run (ordo:projectrun) for these items from ROADMAP.md: Product search, Card checkout and Order tracking page. The group goal: online shop launch, so customers can find products, pay by card and follow their orders.
