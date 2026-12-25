---
title: README
type: note
---

# How this vault works

A shared memory for {{OWNER}} and the AI agents that work with {{OWNER}}. Agents read it at the start of a session and write to it as they work.

Contract version: 1.5.0
Contract adopted: {{DATE}}

The rules are in [[CONTRACT]]. Its section 4 says how much a session reads and what it writes. This file holds only what is specific to this vault.

## This vault
- Mail module: {{MAIL}} (CONTRACT.md section 7)
- Time zone: {{TIMEZONE}} (log times are local wall-clock time in this zone; CONTRACT.md section 3)
- Vault tiers: on (`off` makes every session run the full startup; CONTRACT.md section 4)

## Local additions
(none)
