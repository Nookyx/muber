# Muber issue tracker

Live issues only, one row per issue. An issue leaves this file when the user
confirms it resolved: durable facts move to `KNOWLEDGE.md`, shipped behavior
to `CHANGELOG.md`, and the full record stays in git history. The
`muber-issues` skill (`.agents/skills/muber-issues/SKILL.md`) carries the
method; ticket ids are sequential and never reused.

Next ticket id: MUB-2

| Id | Kind | Title | Status | Spec | Notes |
| --- | --- | --- | --- | --- | --- |
| MUB-1 | design | never-visible not-found lines | parked | KNOWLEDGE.md | Parked at the engine wall: a secret not-found line cannot be hidden addon-side. Facts and the rejected design in KNOWLEDGE.md; full investigation retrievable from git history. |