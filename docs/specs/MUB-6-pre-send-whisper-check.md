# MUB-6: pre-send whisper presence check (B4)

Status: blocked on a short in-game probe (only the maintainer can run it).
Analysis 2026-12-18 against commit `89da3ed`: the check is probably not
usable by Muber at all. Decided 2026-12-18 (user): close MUB-6 as not
feasible if the probe confirms the findings below. The probe has not been run
yet. No code is written for this ticket; Qwen has nothing to implement here.

## Requirement (from the MUB-3 evaluation)

Before Muber whispers a probe target, ask the game whether the target can be
whispered (Wuber's `RequestCanLocalWhisperTarget` layer), so offline names
are never whispered.

## Findings

- Signature: `C_ChatInfo.RequestCanLocalWhisperTarget(whisperTarget)` takes
  a `WOWGUID`, not a name. Its answer arrives as the event
  `CAN_LOCAL_WHISPER_TARGET_RESPONSE`. The API is listed for Forever since
  1.60.1 and carries the predicate `AllowedWhenUntainted`
  ([warcraft.wiki.gg](https://warcraft.wiki.gg/wiki/API_C_ChatInfo.RequestCanLocalWhisperTarget)).
- `AllowedWhenUntainted` usually means only Blizzard's own (untainted) code
  may call it; addon code calling it is blocked. Unverified on Forever.
- Muber has no GUIDs for its probe targets. `CHAT_MSG_ADDON` carries no GUID
  and the client has no name-to-GUID API (`KNOWLEDGE.md`, MUB-1). Gossip,
  helper and seed suggestions are names only. `UnitGUID` works only for unit
  tokens (target, party, mouseover), and probe targets are by definition not
  around the player.
- So even if the API works for addons, Muber could only check players it can
  see, which are exactly the ones it never needs to check.
- How Wuber obtains a GUID for this call is not known; the Wuber source was
  not read for this analysis.
- The two MUB-6 tracker questions about "WHO-driven discovery" and a "WHO
  only" calibration pause no longer apply: MUB-10 removes WHO.

## In-game probe (maintainer)

Out of combat, `/console scriptErrors 1`, then type each line:

1. Listen for the answer:
   `/run local f=MuberWhisperProbe or CreateFrame("Frame","MuberWhisperProbe") f:RegisterEvent("CAN_LOCAL_WHISPER_TARGET_RESPONSE") f:RegisterEvent("ADDON_ACTION_BLOCKED") f:RegisterEvent("ADDON_ACTION_FORBIDDEN") f:SetScript("OnEvent",function(_,e,...) print("probe",e,...) end)`
2. Target another online player, then:
   `/run print(pcall(C_ChatInfo.RequestCanLocalWhisperTarget, UnitGUID("target")))`
3. With a name instead of a GUID:
   `/run print(pcall(C_ChatInfo.RequestCanLocalWhisperTarget, "Tinks Ashbourne"))`
4. Optional, an offline player: an offline friend's GUID from the friends
   list, `/run local i=C_FriendList.GetFriendInfoByIndex(1) print(i and i.name, i and i.connected, i and i.guid)`,
   then line 2 with that GUID in quotes instead of `UnitGUID("target")`.

Record in `KNOWLEDGE.md`: whether step 2 prints a `probe CAN_LOCAL_...` line
(and its status value) or an `ADDON_ACTION_BLOCKED` / `FORBIDDEN` line or an
error, and what step 3 does.

## Decision after the probe

- Blocked, forbidden, or GUID-only (expected): close MUB-6 as not feasible.
  Record the result in `KNOWLEDGE.md` under the existing
  `RequestCanLocalWhisperTarget` entry so nobody re-opens it, and delete
  this spec. Recommended (8/10): the B1 freshness gate, B2 back-off and the
  beta.14 correlation already bound and hide the not-found lines.
- Works with a name (unexpected): write a design for a pre-send check in
  `Discovery.Probe` with its own pacing under `NS.Network` budgets
  (AGENTS.md rule 11) and a failing test first.

## Gates

None until a design exists.
