# Muber issue tracker

Live issues only, one row per issue. An issue leaves this file when the user
confirms it resolved: durable facts move to `KNOWLEDGE.md`, shipped behavior
to `CHANGELOG.md`, and the full record stays in git history. The
`muber-issues` skill (`.agents/skills/muber-issues/SKILL.md`) carries the
method; ticket ids are sequential and never reused.

Next ticket id: MUB-3

| Id | Kind | Title | Status | Spec | Notes |
| --- | --- | --- | --- | --- | --- |
| MUB-1 | design | never-visible not-found lines | in progress | KNOWLEDGE.md | Parked at the engine wall in beta.7, but the beta.8 playtest read 0 on both secret counters while the lines stayed visible, so the "secret line" premise is unconfirmed in the field. beta.9 adds system-line diagnostics (delivered-line counter, ring buffer with per-line secret verdicts) to identify what CHAT_MSG_SYSTEM actually delivers. Facts and the rejected design in KNOWLEDGE.md; full investigation retrievable from git history. |
| MUB-2 | bug | realm identity shows the player surname | parked | - | Forever has no realms; player names are "Firstname Lastname" and servers carry only a region (EU/US) and a ruleset (PVP/Normal/RP-PVP). `Util.RealmName()` falls back to `UnitFullName`'s second return value, which Forever fills with the surname, so `/muber debug` prints "Realm identity: Ashbourne" (the tester's surname). The same value rides the H/G/R/D/X/Q wire packets and feeds `Ruleset()` (always nil on Forever, so the optional helper registry only accepts GLOBAL data); `IsSameRealm` is dead code. Not related to MUB-1: the not-found probe path uses plain names only. Parked pending in-game verification of the actual Forever return values (the UnitName / UnitFullName / UnitNameUnmodified second return, GetRealmName, and the GetCurrentRegion / GetCurrentRegionName APIs; no server-wide ruleset API exists, only per-channel ChatChannelRuleset and C_GameRules game modes); fix direction undecided (return nil vs show region/ruleset vs display-only fix). |