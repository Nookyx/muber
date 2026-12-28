# Muber issue tracker

Live issues only, one row per issue. An issue leaves this file when the user
confirms it resolved: durable facts move to `KNOWLEDGE.md`, shipped behavior
to `CHANGELOG.md`, and the full record stays in git history. The
`muber-issues` skill (`.agents/skills/muber-issues/SKILL.md`) carries the
method; ticket ids are sequential and never reused.

Next ticket id: MUB-146

| Id | Kind | Title | Status | Spec | Notes |
| --- | --- | --- | --- | --- | --- |
| MUB-1 | design | never-visible not-found lines | awaiting confirmation | KNOWLEDGE.md | Implemented; root cause and fix documented in KNOWLEDGE.md. Outstanding: a session where a not-found whisper actually sends (attempts sent none or failed to send). |
| MUB-4 | bug | beacon traffic keeps riding logged-out riders | awaiting confirmation | MUB-4-rider-beacons.md | Implemented per spec and tested offline. Outstanding: in-game proof needs an online driver and a whisper-capable rider (client B is a trial); VERIFICATION.md section 6. |
| MUB-25 | feature | friendly auto-whisper to the offering driver when requesting | awaiting confirmation | - | Implemented (02a57ac): a plain-chat whisper to the offering driver after the request, lockdown-guarded. Requester leg confirmed on 0.20.1-beta.4 (seed build): request recorded, no errors; arrival still blocked by B's trial restriction; VERIFICATION.md section 11. |
| MUB-26 | feature | friendly auto-whisper reply to the requester when accepting | awaiting confirmation | - | Implemented (02a57ac): a plain-chat whisper to the requester on accept, same lockdown mechanics as MUB-25. Outstanding: in-game confirmation; VERIFICATION.md section 11. |
| MUB-32 | feature | payment confirmation whisper to the rider | awaiting confirmation | MUB-32.md | Implemented per spec and tested offline. Outstanding: in-game confirmation of the money-delta payment whisper; VERIFICATION.md section 12. |
| MUB-36 | feature | driver note visible to riders | awaiting confirmation | MUB-36.md | Implemented (b12ca8e): one global note per driver, the Offer Rides editor and the Find-tab note column. Rendering leg re-confirmed on 0.20.1-beta.4 (seed build): a seeded listing shows its note in the table column. Outstanding: the B-to-A wire leg needs a sending client; section 12. |
| MUB-71 | feature | pause network traffic inside dungeons, raids and battlegrounds | awaiting confirmation | MUB-71-instance-pause.md | Implemented per the user's decisions: gate in code (stay joined), Find status line only ("Paused - Disabled in Instances", yellow away dot), no chat print. IsInInstance-based detection (Forever removed IsInBattleGround; kind party/raid/pvp). Eight offline tests; shipped in 0.16.0-beta.4. In-game proof still not run in any session since; re-run VERIFICATION.md section 24. |
| MUB-94 | bug | hard-fail window, result 12 exempt, cantSend drops only background traffic | awaiting confirmation | W-04 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-95 | bug | enqueue success treated as delivery: freshness and state only on send success | awaiting confirmation | W-05 | Re-proof confirmed on 0.20.1-beta.11: "sent" print only after the client accepted the whisper (disconnected, `sent=` +1, `lastResult=0`). Queued-before-acceptance and hard-fail legs stay offline-proven. Awaiting maintainer close, VERIFICATION.md section 28.2. |
| MUB-99 | bug | rider heartbeat cap starves alphabetically-late riders: rotate cursor | awaiting confirmation | W-09 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-100 | bug | incoming requests unthrottled and sender price trusted | awaiting confirmation | W-10 | Local leg confirmed on 0.20.1-beta.11: seeded rows show the claimed price, accepting enforces no payment. Outstanding: per-sender throttle sub-leg, needs a sending client, VERIFICATION.md section 28.4. |
| MUB-101 | bug | whisper listings expire for requests at 150s while visible for 660s | awaiting confirmation | W-11 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-112 | docs | process tiers in AGENTS.md: Tier 1 and Tier 2, no release skipping | awaiting confirmation | W-22 | Implemented in AGENTS.md. Awaiting maintainer sign-off on the process. |
| MUB-138 | feature | cancel a request and expire requests during the session | awaiting confirmation | MUB-138-cancel-expiry.md | Single-client proof confirmed in-game (Cancel visibility, session expiry, Accepted immunity). Outstanding: two-client cancel round-trips, blocked by client constraints, VERIFICATION.md section 29. |
| MUB-139 | feature | complete a ride and show unpaid bookings | awaiting confirmation | MUB-139-complete-unpaid.md | Implemented offline: completion packet (E, protocol 3) plus Paid/Unpaid markers from paidAt; payment reminder dropped. Outstanding: in-game proof, VERIFICATION.md section 31. |
| MUB-140 | feature | decline reasons | open | MUB-140-request-note-decline-reasons.md | Rider note dropped. Fixed decline reason codes on N, no free text; Decline opens a MenuUtil reason menu, fallback Other. Not implemented. |
| MUB-141 | feature | rune-aware offering guard | awaiting confirmation | MUB-141-rune-guard.md | Implemented per spec, tested offline (6 new tests). Single-client legs confirmed on 0.20.1-beta.11: header rune count live, Settings opt-out present/default/tooltip/persistence. Outstanding: core legs (warn/pause/resume) need a Mage with a learned portal, VERIFICATION.md section 30. |
| MUB-142 | feature | rider accept/decline alerts | awaiting confirmation | MUB-142-accept-decline-alerts.md | Implemented on beta.14; round 1 fixes: decline default IG_QUEST_LOG_ABANDON_QUEST, indented accepted:/declined: subrows, pending badge as solid amber dot. No wire change. Outstanding: in-game proof, VERIFICATION.md section 32. |
| MUB-143 | feature | user-selectable Find sorting | open | - | Proposed: sort dropdown (cheapest, highest rated, nearest, name) preserving the here/elsewhere grouping. Local only. |
| MUB-144 | feature | rating riders | open | MUB-144-rider-rating.md | Design decided: request-time self-report (average and count as trailing fields on R) plus a driver-to-rider T rating packet after the ride. Always on, no toggle, no presence change. |
