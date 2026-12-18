# Muber issue tracker

Live issues only, one row per issue. An issue leaves this file when the user
confirms it resolved: durable facts move to `KNOWLEDGE.md`, shipped behavior
to `CHANGELOG.md`, and the full record stays in git history. The
`muber-issues` skill (`.agents/skills/muber-issues/SKILL.md`) carries the
method; ticket ids are sequential and never reused.

Next ticket id: MUB-2

| Id | Kind | Title | Status | Spec | Notes |
| --- | --- | --- | --- | --- | --- |
| MUB-1 | design | never-visible not-found lines | in progress | KNOWLEDGE.md | Parked at the engine wall in beta.7, but the beta.8 playtest read 0 on both secret counters while the lines stayed visible, so the "secret line" premise is unconfirmed in the field. beta.9 adds system-line diagnostics (delivered-line counter, ring buffer with per-line secret verdicts) to identify what CHAT_MSG_SYSTEM actually delivers. Facts and the rejected design in KNOWLEDGE.md; full investigation retrievable from git history. |