# Muber issue tracker

Live issues only, one row per issue. An issue leaves this file when the user
confirms it resolved: durable facts move to `KNOWLEDGE.md`, shipped behavior
to `CHANGELOG.md`, and the full record stays in git history. The
`muber-issues` skill (`.agents/skills/muber-issues/SKILL.md`) carries the
method; ticket ids are sequential and never reused.

Next ticket id: MUB-135

| Id | Kind | Title | Status | Spec | Notes |
| --- | --- | --- | --- | --- | --- |
| MUB-1 | design | never-visible not-found lines | awaiting confirmation | KNOWLEDGE.md | Implemented (beta.14); root cause and fix documented in KNOWLEDGE.md. Outstanding: a session where a not-found whisper actually sends (the 2026-12-19 and 2026-12-22 attempts sent none or failed to send). |
| MUB-4 | bug | beacon traffic keeps riding logged-out riders | awaiting confirmation | MUB-4-rider-beacons.md | Implemented per spec and tested offline. Outstanding: in-game proof needs an online provider and a whisper-capable rider (client B is a trial); VERIFICATION.md section 6. |
| MUB-25 | feature | friendly auto-whisper to the offering mage when requesting | awaiting confirmation | - | Implemented (02a57ac): a plain-chat whisper to the offering mage after the request, lockdown-guarded. Outstanding: in-game confirmation; VERIFICATION.md section 11. |
| MUB-26 | feature | friendly auto-whisper reply to the requester when accepting | awaiting confirmation | - | Implemented (02a57ac): a plain-chat whisper to the requester on accept, same lockdown mechanics as MUB-25. Outstanding: in-game confirmation; VERIFICATION.md section 11. |
| MUB-32 | feature | payment confirmation whisper to the rider | awaiting confirmation | MUB-32.md | Implemented per spec and tested offline. Outstanding: in-game confirmation of the money-delta payment whisper; VERIFICATION.md section 12. |
| MUB-36 | feature | driver note visible to riders | awaiting confirmation | MUB-36.md | Implemented (b12ca8e): one global note per driver, the My Portals editor and the Find-tab note column. Beta.7 confirmed the rendering leg: a seeded listing shows its note in the table column. Outstanding: the B-to-A wire leg needs a sending client; section 12. |
| MUB-71 | feature | pause network traffic inside dungeons, raids and battlegrounds | awaiting confirmation | MUB-71-instance-pause.md | Implemented per the user's decisions: gate in code (stay joined), Find status line only ("Paused - Disabled in Instances", yellow away dot), no chat print. IsInInstance-based detection (Forever removed IsInBattleGround; kind party/raid/pvp). Eight offline tests; shipped in 0.16.0-beta.4. In-game proof still not run in any session since; re-run VERIFICATION.md section 24. |
| MUB-91 | bug | auto-invite in combat: defer invite to PLAYER_REGEN_ENABLED | awaiting confirmation | analysis3/07 W-01 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-92 | bug | HideChannel mutates Blizzard chat frames on every refresh; StatusText must be a pure read | awaiting confirmation | analysis3/07 W-02 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-93 | bug | coalesced combat-aware UI refresh | awaiting confirmation | analysis3/07 W-03 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-94 | bug | hard-fail window, result 12 exempt, cantSend drops only background traffic | awaiting confirmation | analysis3/07 W-04 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-95 | bug | enqueue success treated as delivery: freshness and state only on send success | awaiting confirmation | analysis3/07 W-05 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-97 | feature | layout tokens and golden-geometry tests | awaiting confirmation | analysis3/07 W-07 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-98 | bug | OnChannelEvent bypasses AutoJoinEnabled gate | awaiting confirmation | analysis3/07 W-08 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-99 | bug | rider heartbeat cap starves alphabetically-late riders: rotate cursor | awaiting confirmation | analysis3/07 W-09 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-100 | bug | incoming requests unthrottled and sender price trusted | awaiting confirmation | analysis3/07 W-10 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-101 | bug | whisper listings expire for requests at 150s while visible for 660s | awaiting confirmation | analysis3/07 W-11 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-102 | bug | payment heuristic credits any gold gain | awaiting confirmation | analysis3/07 W-12 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-103 | bug | one-line lockdown consistency: Portals check SetEnabled, minimap Show | awaiting confirmation | analysis3/07 W-13 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-104 | bug | combat lockdown proof session: join/leave, window open, tooltips | awaiting confirmation | analysis3/08, 07 W-14 | Documentation only by decision (W-14); the in-game combat proof itself is pending for the maintainer; VERIFICATION.md section 28. |
| MUB-105 | refactor | split Transport into Channel and PortalServices into Bookings | awaiting confirmation | analysis3/07 W-15 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-111 | bug | hardening: jitter re-roll, dead condition, field counts, 250-byte Unpack, accept print | awaiting confirmation | analysis3/07 W-21 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-112 | docs | process tiers in AGENTS.md: Tier 1 and Tier 2, no release skipping | awaiting confirmation | analysis3/07 W-22 | Implemented in AGENTS.md. Awaiting maintainer sign-off on the process. |
| MUB-134 | design | Modern appearance: Appearance (Classic/Modern) and Theme palettes, Standard layout only | awaiting confirmation | MUB-134-modern-layout.md | Implemented as Standard-only (Appearance Classic/Modern, Theme palettes; the Layout axis with Sidebar/Cards/Split shipped in beta.6 and was reverted on maintainer request). Shipped beta.1-beta.23 and playtest-confirmed through beta.15 (header, cards, buttons, Find, Stats, Portals, labels) and beta.17-beta.21 (rating gate, offline drop, rate-row names); beta.23 fixes the rate-row .width field crash reported on beta.22. Outstanding: final seeded beta.23 playtest confirmation, VERIFICATION.md section 32. The spec predates the revert and is historical. |
