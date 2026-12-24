# 08 - Combat-lockdown audit: what is guarded, what is not

## Management summary

The addon has two different combat models in the code, and only
one of them is written down. The written model, in `AGENTS.md`,
says `UI/MainFrame.lua` has no combat gating and that
`Core/Net/Transport.lua` holds the only lockdown deferrals. The
actual code disagrees: `Util.CanMutateUI()` exists at
`Core/Util.lua:249-255` and is used in `UI/MainFrame.lua`,
`UI/MinimapButton.lua`, `UI/FindTab.lua` and `UI/PortalsTab.lua`.
So the first finding is documentation drift, not code.

Second, the code model is selective, and the selection is
defensible but unproven in places. Text and visibility changes
on addon-owned frames are treated as safe and are left ungated
(the Find tab says so explicitly at `UI/FindTab.lua:633-636`,
and the measured-behaviour reference at
`.agents/skills/muber-addon-workflow/references/taint-and-combat.md:35`
says to update only what is not protected in combat). Structural
mutations on addon-owned frames are gated only in a handful of
places. Mutations of Blizzard-owned frames are gated only in
one place. Protected actions are gated everywhere except one.

The confirmed defects are few and fixable:

1. **Auto-invite in combat** (`Services/PortalServices.lua:178-184`):
   `InvitePlayer` calls `C_PartyInfo.InviteUnit` inside `pcall`
   with no `InCombatLockdown()` check. `pcall` does not prevent
   `ADDON_ACTION_BLOCKED` taint. This is the only unguarded
   protected action in the codebase.
2. **`HideChannel` mutates Blizzard chat frames ungated**
   (`Core/Net/Transport.lua:96-107`), and it runs from
   `CheckChannel` (`:202-204`) on every `UI:Refresh`, because
   `RefreshSettings` calls `Transport.StatusText()`
   (`UI/SettingsTab.lua:245`), which calls `CheckChannel(false)`
   (`Core/Net/Transport.lua:636-637`). A packet in combat can
   therefore reach `ChatFrame_RemoveChannel` on every built
   chat frame.
3. **A structural-mutation gap in the refresh path**: on-demand
   row creation, scroll-child resizing and Stats-pool
   re-anchoring run ungated from `UI:Refresh()`, which is
   reachable from `CHAT_MSG_ADDON`, channel events and the
   5-second maintenance ticker. Text updates are fine; these
   are not text updates.

Everything else is either properly gated, unproven and needing a
single in-game proof session, or a deliberate design choice that
should be recorded rather than fixed. There is no
`PLAYER_REGEN_ENABLED` handler anywhere in the codebase, so
anything deferred by a gate is dropped silently and re-applied
only by the next refresh. That is acceptable for display state,
and not acceptable for the invite. The fix pattern is in the
last section.

## Method and evidence standard

Every `InCombatLockdown`, `CanMutateUI`, `InChatMessagingLockdown`
and `ChatMessagingLocked` call site was grepped, then every
protected or lockdown-sensitive call was enumerated:
`CreateFrame`, `Show`/`Hide`/`SetShown`, `SetPoint`,
`ClearAllPoints`, `SetSize`/`SetWidth`, `SetEnabled`,
`SetChecked`, `SetOwner`, `EnableMouse`, `RegisterForDrag`,
`StartMoving`, `SetAttribute`, and the client APIs
`InviteUnit`, `SendChatMessage`, `SendAddonMessage`,
`JoinTemporaryChannel`, `JoinChannelByName`, `LeaveChannelByName`,
`ChatFrame_RemoveChannel`, `ChatFrameUtil.RemoveChannel`,
`ChatFrame_AddMessageEventFilter`, `PlaySound`.

Classification used here:

- **Confirmed defect**: a protected action or a Blizzard-frame
  mutation with no guard on any reachable path, where the
  protected status is established by the AGENTS hard rule or
  by the measured-behaviour reference.
- **Structural gap**: an addon-owned-frame mutation of the
  kind AGENTS lists as locked (`CreateFrame`, `Show`/`Hide`,
  `SetPoint`, `SetSize`, `SetEnabled`, `SetOwner`) with no
  guard. Probably safe in practice for addon-owned frames,
  unproven on Forever, and inconsistent with the gates that
  already exist next to it.
- **Unknown, verify**: an API whose lockdown status on Forever
  is not established by anything in this repository
  (channel join and leave).
- **Gated**: a guard is present on every reachable path.
- **Text-only**: `SetText`, `SetTextColor`, `SetAtlas`,
  `SetTexture`, `SetVertexColor`, `SetChecked` on a widget
  already shown. Treated as safe by design in this codebase;
  unproven, but a different risk class from the above.

`InChatMessagingLockdown` (chat messaging) and `InCombatLockdown`
(combat) are different queries. This audit does not conflate
them: a path gated only on chat messaging lockdown is gated
for chat sends, not for frame mutation, and vice versa.

## Guard inventory (what exists today)

| Guard | Definition | Callers |
| --- | --- | --- |
| `Util.CanMutateUI()` | `Core/Util.lua:249-255`: `pcall(InCombatLockdown)`, false only when the query succeeds and reports locked. Fail-open when the API is missing or the query errors. | `UI/MainFrame.lua:102, 209, 297`; `UI/MinimapButton.lua:25, 127, 142, 145, 241, 252`; `UI/FindTab.lua:880`; `UI/PortalsTab.lua:450`. |
| `IsLocked()` (Transport-local) | `Core/Net/Transport.lua:60-68`: `holdUntil` expiry or `C_ChatInfo.InChatMessagingLockdown`. | `SendRaw` `:430`; `FlushQueue` `:525`. |
| `ChatMessagingLocked()` (Services-local) | `Services/PortalServices.lua:121-128`: `C_ChatInfo.InChatMessagingLockdown` only. | `ChatWhisper` `:189`. |
| Inline `InCombatLockdown` check | `Core/Net/Transport.lua:151-154` in `KeepAfterGameChannels`. | Chat-channel slot swaps only. |
| `Transport.instancePaused` | `Core/Net/Transport.lua:311-340`: instance pause, not combat. Gates the maintenance ticker (`Muber.lua:29-34`) and `Enqueue` (`Transport.lua:559`). | Not a combat guard; do not confuse the two. |

No `PLAYER_REGEN_ENABLED` or `PLAYER_REGEN_DISABLED` event is
registered anywhere (`Muber.lua:7-14` registers twelve events,
neither of them). There is no after-combat queue. Gated
mutations are dropped and re-applied by the next refresh, if
one comes.

## Confirmed defects

### C1. Auto-invite has no lockdown gate (high)

`Services/PortalServices.lua:178-184`:

```lua
local function InvitePlayer(name)
    local api = C_PartyInfo and type(C_PartyInfo.InviteUnit) == "function" and C_PartyInfo.InviteUnit or nil
    if not api and type(InviteUnit) == "function" then api = InviteUnit end
    if not api or type(name) ~= "string" or name == "" then return false end
    local ok, result = pcall(api, name)
    return ok and result ~= false
end
```

The call site is `ReplyToRequest` at `:771`, reachable from the
My Portals Accept button (`UI/PortalsTab.lua:614`) and from
`/muber accept` (`Core/Commands.lua:119-125`). A driver who
accepts in combat gets `ADDON_ACTION_BLOCKED` and the invite
silently fails; the accept whisper itself is fine because it
goes through the outbox. The accept print at `:763` claims
"Accepted ... and invited them" unconditionally, which is
wrong in exactly this case and in the chat-lockdown case.

Recommendation: gate on `InCombatLockdown()` and either defer
the invite keyed by customer to `PLAYER_REGEN_ENABLED` (the
canonical pattern in the taint reference, `references/taint-and-combat.md:51-55`)
or skip with a chat line and word the print on the return value.
Do not rely on `pcall`. This gate is also a prerequisite for
any batch-accept work, which multiplies the exposure.

### C2. `HideChannel` mutates Blizzard chat frames on every refresh (high)

`Core/Net/Transport.lua:96-107` loops over every `ChatFrameN`
and calls `ChatFrame_RemoveChannel` or
`ChatFrameUtil.RemoveChannel`. It is called unconditionally
from `CheckChannel` when the channel is already joined
(`:202-204`). `CheckChannel` is called from
`Transport.StatusText()` (`:636-637`), and `RefreshSettings`
calls `StatusText()` (`UI/SettingsTab.lua:245`). `UI:Refresh()`
calls every built tab (`UI/MainFrame.lua:163-171`), and
`UI:Refresh()` is called from `CHAT_MSG_ADDON` handling,
channel events (`Muber.lua:112-122`), and every Services
mutator (41 call sites grepped). The sibling function
`KeepAfterGameChannels` in the same `CheckChannel` call is
gated on `InCombatLockdown()` (`:151-154`); `HideChannel` is
not. The asymmetry is the finding.

Whether `ChatFrame_RemoveChannel` is itself protected on
Forever is unproven in this repository, which is exactly why
the sibling swap was gated. Treat it as a Blizzard-frame
mutation that must be gated or deferred, not as a harmless
helper.

Recommendation: gate `HideChannel` on `InCombatLockdown()`
the same way `KeepAfterGameChannels` is gated, or defer it to
the after-combat flush. Also cache `StatusText()` so a
refresh does not re-run the channel sweep at all (see rank 2
in `07`); the gate alone still leaves a chat-frame mutation
on every refresh out of combat.

### C3. Refresh creates and re-anchors frames ungated (medium)

`UI:Refresh()` (`UI/MainFrame.lua:141-172`) is reachable in
combat from `CHAT_MSG_ADDON` (`Muber.lua:105-106`), from
`CHANNEL_UI_UPDATE` / `CHAT_MSG_CHANNEL_NOTICE*` (`:112-115`),
from `ZONE_CHANGED_NEW_AREA` (`:117-122`), and from the
maintenance ticker's `Beacons.Tick` / `Presence.Tick` /
`Discovery.Maintain` (`:22-48`). Inside it:

- `UI:RefreshFind` creates mage rows on demand
  (`UI/FindTab.lua:632-638`) via `CreateMageRow` (`:128-130`:
  `CreateFrame`, `SetSize`, `SetPoint`) and resizes the scroll
  child (`:728`).
- `UI:RefreshStats` re-anchors the pool with
  `ClearAllPoints` + `SetPoint` (`UI/StatsTab.lua:193-194`).
- `UI:RefreshPortals` calls `entry.check:SetEnabled`
  (`UI/PortalsTab.lua:531`) while the comment at `:524-529`
  claims "Show/Enable are plain widget state and always
  apply", directly contradicting the gated
  `onlineButton:SetEnabled` at `:450` in the same function.
  `entry.check:Show()` at `:530` is also ungated.
- `UI:RefreshBadge` (`UI/MainFrame.lua:116-126`) shows and
  hides the My Portals counter ungated.

None of these is a Blizzard frame. On the measured-behaviour
reference, addon-owned frames are not protected. But AGENTS
lists `CreateFrame`, `Show`/`Hide`, `SetPoint` and
`SetEnabled` as locked, the code already gates the identical
operations in four other places, and nothing in this
repository proves Forever behaves the same way for this
addon's own frames. The Find tab comment at `:633-636`
("the whole window is built and mutated outside combat
gating") records the assumption; it is not evidence.

Recommendation: do not patch these one by one. Coalesce
refreshes (rank 2 in `07`) and make the coalesced flush
combat-aware: in combat, refresh text and colors only, and
defer structural work (row creation, scroll-child resize,
pool re-anchoring, `SetEnabled`, `Show`/`Hide` on
non-badge widgets) to a keyed `PLAYER_REGEN_ENABLED` flush.
Until that lands, gate the two one-line inconsistencies
(`PortalsTab.lua:531`, `MinimapButton.lua:146`) so the code
stops contradicting itself.

## Unknown, verify in game (do not fix by guessing)

### U1. Channel join and leave in combat

`Transport.CheckChannel` calls `JoinTemporaryChannel` or
`JoinChannelByName` directly (`Core/Net/Transport.lua:229-235`),
and `Transport.Disconnect` calls `LeaveChannelByName`
(`:268-278`). Neither checks `InCombatLockdown()`. Reachable
paths: the maintenance ticker (`Muber.lua:40`), `OnChannelEvent`
(`Transport.lua:733-738`, called from `Muber.lua:114, 121`),
`SendChannel`'s retry (`Transport.lua:609`), `Commands.Connect`,
the Find Connect button (`UI/FindTab.lua:270-276`), and
`Services.SetOnline` (`Services/PortalServices.lua:453`).

Chat-channel join and leave are probably not combat-protected
(they are chat state, not action state, and the client joins
channels from the chat UI in combat in practice), but
"probably" is not a measurement, and this repository contains
no proof either way. One playtest leg settles it: join and
leave MuberNet from combat and watch for
`ADDON_ACTION_BLOCKED` with `taintLog` on. If it blocks, gate
both behind `InCombatLockdown()` and defer the join; if it
does not, record the measurement in `docs/VERIFICATION.md`
and leave the code alone.

### U2. `InstallFilters` mutates chat-frame filters

`Transport.InstallFilters` (`Core/Net/Transport.lua:696-731`)
registers `ChatFrame_AddMessageEventFilter` /
`ChatFrameUtil.AddMessageEventFilter` on Blizzard chat frames.
It is called from `ADDON_LOADED` (`Muber.lua:79`) and retried
every maintenance tick until both filters install
(`Muber.lua:37`). If the filter API is unavailable at login,
the retry can run in combat. Low likelihood, same class as
C2. Gate the retry on `InCombatLockdown()` or accept and
record the risk; do not guess.

### U3. `OpenWhisper` and tooltip `SetOwner`

`Widgets.OpenWhisper` calls `ChatFrameUtil.SendTell`
(`UI/Widgets.lua:44-49`). The comment says it only preps the
edit box and is not a protected send; that is plausible but
unproven here. `Widgets.SetControlTooltip` calls
`GameTooltip:SetOwner` and `GameTooltip:Show()`
(`UI/Widgets.lua:28-32`) on hover, and `AddRowHover` shows and
hides a highlight texture (`:153-154`). `SetOwner` is on the
AGENTS locked list. These are hover-driven and unlikely to
matter in combat, but they are the only `SetOwner` calls in
the codebase and they are ungated. One in-game pass with
`taintLog` over hovering the window in combat settles all
three.

## Gated correctly (keep; do not touch)

| Path | Guard | Evidence |
| --- | --- | --- |
| Tab switch | `CanMutateUI()` | `UI/MainFrame.lua:102` |
| Close button | `CanMutateUI()` | `UI/MainFrame.lua:209` |
| Window open, tab switch | `CanMutateUI()` else text-only `Refresh()` | `UI/MainFrame.lua:297-301` |
| Minimap toggle close | `CanMutateUI()` | `UI/MinimapButton.lua:25` |
| Minimap reset re-anchor | `CanMutateUI()` | `UI/MinimapButton.lua:127` |
| Minimap hide / create | `CanMutateUI()` | `UI/MinimapButton.lua:142, 145` |
| Minimap drag re-anchor | `CanMutateUI()` per `OnUpdate` frame | `UI/MinimapButton.lua:241, 252` (DB write deliberately ungated, `:110-118`) |
| Request button visibility | `CanMutateUI()` | `UI/FindTab.lua:880` |
| Online button enable | `CanMutateUI()` | `UI/PortalsTab.lua:450` |
| Chat-channel slot swaps | `InCombatLockdown()` | `Core/Net/Transport.lua:151-154` |
| Addon-message sends | `IsLocked()` (chat messaging lockdown + hold) | `Core/Net/Transport.lua:430, 525` |
| Plain-chat whispers | `ChatMessagingLocked()` | `Services/PortalServices.lua:189` |
| Press shrink (`SetSize` on a texture) | Deliberately ungated, with rationale | `UI/MinimapButton.lua:60-66` (texture region, not a protected frame) |

## Text-only refresh: safe by design, unproven

The bulk of `UI:RefreshFind`, `UI:RefreshPortals`,
`UI:RefreshFavorites`, `UI:RefreshStats` and
`UI:RefreshSettings` is `SetText`, `SetTextColor`,
`SetAtlas`, `SetTexture`, `SetVertexColor` and `SetChecked`.
Nothing in this repository proves or disproves that these
are blocked in combat on Forever for addon-owned frames.
The reference says in-combat updates of non-protected
things are fine; the AGENTS hard rule says "otherwise
modify frames" is locked. The coalesced, combat-aware
refresh recommended under C3 resolves the ambiguity by
not doing them in combat at all, which is the only
position both documents support.

## Entry-point map (where combat can reach the UI)

| Entry | Guard today | Reaches structural UI in combat? |
| --- | --- | --- |
| `CHAT_MSG_ADDON` (`Muber.lua:105-106`) | None; `Inbox` handlers call `UI:Refresh()` | Yes, via C3 |
| `CHANNEL_UI_UPDATE` / `CHAT_MSG_CHANNEL_NOTICE*` (`Muber.lua:112-115`) | None | Yes, via `OnChannelEvent` + `Refresh` |
| `ZONE_CHANGED_NEW_AREA` (`Muber.lua:117-122`) | None | Yes |
| `PLAYER_MONEY` (`Muber.lua:133-136`) | `ChatWhisper` gated; `UI:Refresh()` not | Text only, via payment handler |
| Maintenance ticker, 5s (`Muber.lua:22-48`) | Instance pause only | Yes, via `Beacons.Tick` / `Presence.Tick` |
| `PLAYER_ENTERING_WORLD` delayed 2s (`Muber.lua:102-103`) | None | Possibly, if entering world into combat |
| `/muber` show (`Core/Commands.lua:59-60`) | None on `UI:Show()` | Yes, via C4 below |
| `/muber accept` / decline (`Core/Commands.lua:119-125`) | None on invite | Yes, via C1 |
| Minimap click (`UI/MinimapButton.lua:264-266`) | Close gated, open not | Yes, via C4 below |
| Main frame drag (`UI/MainFrame.lua:189-190`) | None | Yes, `StartMoving` |

## Additional structural gap not in the confirmed list

### C4. `UI:Show()` creates the whole window ungated

`UI:Show()` (`UI/MainFrame.lua:176-292`) builds the frame,
tab shell and all five tabs with `CreateFrame`, `SetPoint`,
`SetSize` and `SetMovable`, then calls `frame:Show()` at
`:292`. Only the tab switch after it is gated (`:297-301`).
Reachable in combat from `/muber` and from the minimap open
branch (`UI/MinimapButton.lua:28`, whose comment says opening
"mirrors the ungated /muber path"). If addon-owned frames
are not protected, this is harmless and the comment is
correct; if AGENTS's strict reading is the client's
behaviour, it is the largest single unguarded mutation in
the codebase. The combat-aware refresh work should decide
this once, with a `taintLog` pass, and then make the
decision visible in one place instead of leaving it as a
comment in two files.

## Recommended fix pattern

1. Add `PLAYER_REGEN_ENABLED` to `Muber.lua:7-14` and a
   keyed `AfterCombat(key, fn)` queue in `Core/Util.lua`,
   following the pattern in
   `.agents/skills/muber-addon-workflow/references/taint-and-combat.md:51-55`.
   Repeated requests for the same key collapse into one.
2. Route the deferred work through it: invite (C1),
   `HideChannel` (C2), structural refresh (C3), window
   creation (C4 if the proof says it blocks), filter retry
   (U2).
3. Make `UI:Refresh()` coalesce first (rank 2 in `07`):
   mark dirty, flush once per frame or 0.2 seconds, and in
   combat flush text only. This removes most of the
   refresh-path risk without touching every tab.
4. Fix the two one-line contradictions now, before the
   larger work: `UI/PortalsTab.lua:531` (`SetEnabled`
   gated, as `:450` already is) and
   `UI/MinimapButton.lua:146` (`Show()` gated, as `:142`
   already is).
5. Record the measurements in `docs/VERIFICATION.md`:
   join/leave in combat (U1), tooltip/whisper hover in
   combat (U3), window open in combat (C4). Then delete
   the stale AGENTS description of `UI/MainFrame.lua` and
   update it to describe `Util.CanMutateUI` and the
   after-combat queue.
