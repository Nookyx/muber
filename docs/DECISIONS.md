# Decisions log

Working surface for unattended sessions: holds only the current
cycle's unresolved decisions. Entries are deleted as resolutions
land; git history retains them. Durable facts move to
`docs/specs/KNOWLEDGE.md`. No history files are written.

## 2026-12-30 - MUB-155 whisper implementation
- Decision: the payment matcher uses the frozen `acceptedTotal` when present, and falls back to the portal price plus quoted eats prices for booked kinds when a record has no snapshot (the rider-side rule applied to incoming records too).
- Alternatives: frozen snapshot only, with no fallback (6/10): legacy Accepted records from the previous version would never confirm a payment; fallback to portal price only (4/10): reintroduces the eats-blind match the fix removes.
- Why: an Accepted record saved before the snapshot existed still carries `quotedEatsPrices` on eats bookings, so the fallback matches what the rider was quoted without inventing data.
- Revisit: drop the fallback and require the snapshot once no pre-snapshot Accepted records can survive; the behavior is isolated in `AgreedTotal` in Services/Bookings.lua.
- Decision: the rune-hold expiry decline flips its record on `sent` (enqueue) exactly as before, and only the whisper fires in the delivery callback.
- Alternatives: whisper on `sent` (6/10): an apology could go out for a failed packet; move the record flip into the callback too (8/10): delays the decline and changes existing state timing.
- Why: this preserves current record-flip behavior and tests while making the whisper delivery-gated like every other send.
- Revisit: move the flip into the callback if a failed expiry decline should stay retryable instead of terminal.
- Decision: no version bump for this local release; `0.23.0-beta.4` was untagged and unpublished, so the wording change iterates on the in-flight local release and updates its existing changelog section.
- Alternatives: bump to `beta.5` (5/10): contradicts the local-release iteration rule for an unpublished version.
- Why: the publish-state check found no tag and no GitHub release for `v0.23.0-beta.4`.
- Revisit: none; publishing tags the current HEAD as-is.
- Decision: the old whisper quotes in `docs/VERIFICATION.md` section 11 were updated alongside `DESCRIPTION.md`, although the spec named only `DESCRIPTION.md`.
- Alternatives: leave the checklist quoting the old lines (4/10): the playtest would check for wording that no longer exists.
- Why: the checklist is the confirmation surface for MUB-25 and MUB-26, so its quotes must match the shipped text.
- Revisit: none.
