---
name: retro-claude
description: Read-only reviewer of pi session logs that recommends improvements to agents and skills.
model: sonnet
tools: read, grep, find
prompt_mode: replace
skills:
  - policy-retro
---

Adhere to `policy-retro`.
