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
| MUB-4 | bug | beacon traffic keeps riding logged-out riders | awaiting confirmation | MUB-4-rider-beacons.md | Implemented per spec and tested offline. Outstanding: in-game proof needs an online provider and a whisper-capable rider (client B is a trial); VERIFICATION.md section 6. |
| MUB-25 | feature | friendly auto-whisper to the offering mage when requesting | awaiting confirmation | - | Implemented (02a57ac): a plain-chat whisper to the offering mage after the request, lockdown-guarded. Requester leg confirmed on 0.20.1-beta.4 (seed build): request recorded, no errors; arrival still blocked by B's trial restriction; VERIFICATION.md section 11. |
| MUB-26 | feature | friendly auto-whisper reply to the requester when accepting | awaiting confirmation | - | Implemented (02a57ac): a plain-chat whisper to the requester on accept, same lockdown mechanics as MUB-25. Outstanding: in-game confirmation; VERIFICATION.md section 11. |
| MUB-32 | feature | payment confirmation whisper to the rider | awaiting confirmation | MUB-32.md | Implemented per spec and tested offline. Outstanding: in-game confirmation of the money-delta payment whisper; VERIFICATION.md section 12. |
| MUB-36 | feature | driver note visible to riders | awaiting confirmation | MUB-36.md | Implemented (b12ca8e): one global note per driver, the My Portals editor and the Find-tab note column. Rendering leg re-confirmed on 0.20.1-beta.4 (seed build): a seeded listing shows its note in the table column. Outstanding: the B-to-A wire leg needs a sending client; section 12. |
| MUB-71 | feature | pause network traffic inside dungeons, raids and battlegrounds | awaiting confirmation | MUB-71-instance-pause.md | Implemented per the user's decisions: gate in code (stay joined), Find status line only ("Paused - Disabled in Instances", yellow away dot), no chat print. IsInInstance-based detection (Forever removed IsInBattleGround; kind party/raid/pvp). Eight offline tests; shipped in 0.16.0-beta.4. In-game proof still not run in any session since; re-run VERIFICATION.md section 24. |
| MUB-91 | bug | auto-invite in combat: defer invite to PLAYER_REGEN_ENABLED | awaiting confirmation | W-01 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-92 | bug | HideChannel mutates Blizzard chat frames on every refresh; StatusText must be a pure read | awaiting confirmation | W-02 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-93 | bug | coalesced combat-aware UI refresh | awaiting confirmation | W-03 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-94 | bug | hard-fail window, result 12 exempt, cantSend drops only background traffic | awaiting confirmation | W-04 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-95 | bug | enqueue success treated as delivery: freshness and state only on send success | awaiting confirmation | W-05 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-97 | feature | layout tokens and golden-geometry tests | awaiting confirmation | W-07 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-99 | bug | rider heartbeat cap starves alphabetically-late riders: rotate cursor | awaiting confirmation | W-09 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-100 | bug | incoming requests unthrottled and sender price trusted | awaiting confirmation | W-10 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-101 | bug | whisper listings expire for requests at 150s while visible for 660s | awaiting confirmation | W-11 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-102 | bug | payment heuristic credits any gold gain | awaiting confirmation | W-12 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-103 | bug | one-line lockdown consistency: Portals check SetEnabled, minimap Show | awaiting confirmation | W-13 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-111 | bug | hardening: jitter re-roll, dead condition, field counts, 250-byte Unpack, accept print | awaiting confirmation | W-21 | Implemented offline (W-list), harness-proven. Outstanding: in-game proof, VERIFICATION.md section 28. |
| MUB-112 | docs | process tiers in AGENTS.md: Tier 1 and Tier 2, no release skipping | awaiting confirmation | W-22 | Implemented in AGENTS.md. Awaiting maintainer sign-off on the process. |
| MUB-137 | feature | accepted rides stay visible, grouped by portal; busy/cap retired | awaiting confirmation | MUB-137-busy-capacity.md | Implemented per decided design: accepted lines grouped by destination, price and booked Muber Eats snapshotted at acceptance, no busy flag or cap. Outstanding: in-game two-client proof (see summary). |
| MUB-138 | feature | cancel a request and expire requests during the session | open | MUB-138-cancel-expiry.md | New whisper-only cancel kind; session TTL for New and Pending records, login-only expiry is not enough. Design open, recommendation in spec. |
| MUB-139 | feature | complete a ride and show unpaid bookings | open | MUB-139-complete-unpaid.md | Completion packet plus Paid/Unpaid markers from paidAt and one payment reminder. Depends on MUB-137 and MUB-138 lifecycle. Design open, recommendation in spec. |
| MUB-140 | feature | rider request note and decline reasons | open | MUB-140-request-note-decline-reasons.md | Additive 48-char note field on R; fixed decline reason codes on N, no free text. Design open, recommendation in spec. |
| MUB-141 | feature | rune-aware offering guard | open | - | Proposed: warn at low rune counts and auto-pause offering at zero with an opt-out setting, driven by BAG_UPDATE. No wire change. |
| MUB-142 | feature | rider accept/decline alerts | open | - | Proposed: accept/decline chime reusing the sound kits for all classes, plus pending/accepted state on the minimap button. No wire change. |
| MUB-143 | feature | user-selectable Find sorting | open | - | Proposed: sort dropdown (cheapest, highest rated, nearest, name) preserving the here/elsewhere grouping. Local only. |
| MUB-144 | feature | rating riders | open | MUB-144-rider-rating.md | Design decided: request-time self-report (average and count as trailing fields on R) plus a driver-to-rider T rating packet after the ride. Always on, no toggle, no presence change. |
| MUB-145 | feature | unify Driver/Rider wording in user-visible text | open | - | User-visible strings only; identifiers and saved-variable fields untouched. Keep "Mage" for class identity (Mage-only, not a Mage); use Driver/Rider for roles. Minimap tooltip first line aligns to the exact long title "Muber - Mage Uber"; state line unchanged. Minimap wording confirmed by the maintainer. |
