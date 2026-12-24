# Muber analysis 2 - index

Analysis only. No production code, no tests, no commits, no release.
This directory is temporary scratch for review; delete it once the
findings are acted on. `docs/analysis/` was not read.

## Management summary

- Baseline is green: `lua5.1 tools/check.lua` passes and
  `lua5.1 tests/run.lua` passes 238 tests, 0 failed. The problems below
  are scale, robustness and process risks that the offline harness
  cannot see, plus a small number of code-provable defects.
- The network design is sound at the scale it was built for (a handful
  of mages on one channel). It does not scale to hundreds or thousands
  of concurrent users: the egress outbox is 1 message/second with a
  40-item queue, channel queries trigger one reply from every client
  on the channel, and every inbound packet repaints every tab. The
  binding constraint at scale is the client itself (UI refresh, frame
  count), not the wire format.
- There are 5 confirmed defects worth fixing first, including an
  auto-join setting that is bypassed by ordinary channel events, an
  enqueue-versus-delivery conflation that marks bookings accepted when
  they may never have been sent, and a payment heuristic that credits
  any gold gain to the first unpaid booking. See `02`.
- The UI is coherent and heavily playtested, but it is a dense
  spreadsheet in a 1280x720 window. A grouped, card-based Find tab
  with search, price filters and a sticky request bar would be easier
  to scan and is mostly a layout change. See `03` and the images in
  `img/`.
- A modern art style is cheap only if a theme layer is built first.
  Today colors are inline in 37 places and the frame is a stock
  Blizzard template. Recommend: a small palette module plus three
  built-in themes, with the current look as the default. Do not
  restyle by hand-editing tabs. See `04`.
- The highest-value features are delivery confirmation, request
  throttling, a price-match check, and a Favorites-first / search
  Find tab. The wire is already mostly there; most of these are
  local. See `05`.
- Implementation is slow for structural reasons, not effort reasons:
  pixel-perfect layout is asserted in hundreds of harness tests, every
  refresh repaints everything, the harness cannot model several real
  client behaviors (send-result 12, secret not-found lines, font
  metrics), and the playtest loop needs two live clients. The fix is
  cheaper tests (behavior over coordinates), a dirty-flag refresh,
  and a send-result matrix in the harness. See `06`.

## Documents

| File | Question answered |
| --- | --- |
| `01-scaling-and-network-limits.md` | How does the addon scale to hundreds or thousands of users, and what limits do the WoW server and APIs impose? |
| `02-bugs-and-latent-defects.md` | Obvious and latent bugs, with evidence and severity. |
| `03-ui-improvement.md` | What a cleaner UI looks like, with ASCII art and ImageMagick samples. |
| `04-artstyle-and-themes.md` | Modern art style and changeable themes: options rated, recommendation. |
| `05-feature-improvements.md` | Feature improvements and new features: options rated, recommendation. |
| `06-structure-and-velocity.md` | Why implementation is slow, and what refactorings would speed it up. |

## Decisions made in the user's place (unattended)

1. Analysis only, no release. The `implement-unattended` skill normally
   closes with a release, but the request explicitly said "do not make
   any changes" and to write results into `docs/analysis2`. The
   analysis-only reading wins; nothing was committed or pushed.
   Decisions are recorded here, not in `docs/DECISIONS.md`, for the
   same reason.
2. One document per question plus this index, each opening with a
   management summary, as requested.
3. Bug confidence is labeled CONFIRMED (provable from code plus
   verified API data), LIKELY (strong code evidence, one in-game
   unknown), or SUSPECT (needs in-game measurement). Nothing is
   presented as a proven in-game failure unless the code proves it.
4. ImageMagick mocks are schematics drawn from the code's geometry,
   not screenshots. They are labeled as such wherever they appear.
5. `docs/analysis/` was not opened at any point.

## Baseline evidence

- `lua5.1 tools/check.lua`: all checks passed (2 warnings: two test
  files over 900 lines, `tests/ui_find_test.lua` 1160,
  `tests/ui_portals_test.lua` 1036).
- `lua5.1 tests/run.lua`: 238 passed, 0 failed.
- WoW Forever API facts used were checked with the `wow` MCP server
  (flavor `forever`), notably the `SendAddonMessageResult` enum.
  Where the API documentation gives no number (server throttle
  rates, channel membership caps), this analysis says so instead of
  inventing one.
- Working tree was dirty on arrival (`.gitignore` modified, adding a
  `docs/analysis/` entry). Left untouched.
