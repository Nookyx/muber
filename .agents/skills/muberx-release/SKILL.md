---
name: "muberx-release"
description: "Use when releasing or pre-releasing MuberX, including local releases: version bump, CHANGELOG section, gates, package smoke test, tagging, pushing, and verifying the GitHub release workflow and CurseForge import with gh. Local releases build with seeds, install into the local client, and never push; publishing a confirmed local release tags the current HEAD. The tag-triggered workflow is the publisher; this skill is the cockpit around it."
---

# MuberX release

Two paths, and they are not interchangeable:

- **Published release** (§0-§6): bump, changelog, gates, package, tag,
  push. `.github/workflows/release.yml` (triggered by `v*` tag pushes) is
  the single publisher: it verifies the tag against the TOC version, runs
  both gates, packages the TOC-listed runtime files, and creates the
  GitHub release. CurseForge then imports it through its repository
  webhook. This skill is the cockpit: it prepares, tags, pushes, and
  verifies.
- **Local release** (§2b): same bump and changelog draft, gates, and
  package, but with seeds always enabled and installed into the local
  game client for playtesting. Never tag, never push, never run `gh`.
  A confirmed local release is published later by tagging the current
  HEAD (§3); an unconfirmed one just keeps iterating (§2b).

Do NOT create releases with `gh release create` directly unless the workflow
is broken and the maintainer explicitly approves the fallback.

## 0. Preconditions

- This skill is the release process: `AGENTS.md` §Release process points
  here. Read the Hard rules at the bottom of this file before tagging.
- Both gates pass locally: `lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`.
- A local release (§2b) needs only the gates and a clean `git status` on
  `main`; it never touches `gh` or SSH. The checks below apply to a
  published release only.
- `git status` clean, on `main`, and `main` contains everything to ship.
- `gh auth status` succeeds and `gh api repos/Nookyx/muberx --jq .full_name`
  returns the repository (gh covers the API and release verification).
- Git transport is SSH (§3 carries the full procedure): confirm now that
  `ssh-add -l` lists the maintainer's key; if it does not, get the key
  loaded before starting the release.

## 1. Version and changelog

### Split decision: bump kind and starting point

Answer both questions before bumping; if either is ambiguous, ask the
maintainer first (AGENTS.md rule 1) and do not guess. Record the
classification in the release work only, never in a code comment.

**Starting point** is the last *published* release, not the TOC when a
local release is in flight. If an unpublished §2b local release is in
flight, first decide keep or supersede: keep means no bump at all;
supersede means a fresh §1 bump from the last published release, with
the draft section merged into the new one. Otherwise the starting
point is the newest published GitHub release tag. If every published
tag is suffixed, the starting point is a prerelease, even if the work
is ready to go stable.

**Channels are alpha and beta only.** CurseForge has exactly three
release types, `alpha`, `beta`, and `release` (verified against the
CurseForge Upload API and File Release Types support docs). Automatic
packaging sets the type from the tag name alone: a tag containing
`alpha` becomes an alpha file, a tag containing `beta` becomes a beta
file, and any other tag becomes a `release` file. Alpha and beta files
sync to the CurseForge App only for users who opt into them; a
`release` file syncs by default. Do not use RC: a `-rc` tag would be
imported by the webhook as a stable `release` file even though GitHub
marks it a prerelease, so the candidate would ship as the default
download. Beta is this project's release-candidate stage. Promote to
stable by dropping the suffix.

**Bump kind**, judged on the delta since the starting point:

- **Major**: breaking against a stable contract: a protocol-version
  bump that drops the previous stable, a saved-variable reset that
  needs a fresh install, or removal of core behaviour. Only for
  releases at or above `1.0.0`.
- **Minor**: a new backward-compatible player feature or behaviour.
  Before `1.0.0`, breaking wire or saved-variable changes also ride a
  minor bump.
- **Patch**: a fix, wording, layout, internal-only, or polish change
  with no new feature and no wire or saved-variable change. A wire or
  saved-variable bump is never a patch.

Before the first stable release, `0.x` minors carry breaking changes
(as the history shows) and major is reserved for the `1.0.0` milestone,
which is a maintainer decision and never automatic from a delta. The
first stable release may be a `0.x` version.

**Decision:**

| Starting point | Outcome |
|---|---|
| Prerelease `<base>-alpha.N` or `<base>-beta.N`, work fits the base and is not ready | Same channel, next number: `alpha.N+1` or `beta.N+1`. No base bump for any kind while the base is unpromoted; the kind does not bump the base again once the base is in prerelease. The agent classifies the delta since the last published release and bumps the suffix without asking; a new feature, wire change, or saved-variable change alone does not justify a base bump here. Only when the work no longer fits the base does the agent propose a new base and confirm it with the maintainer. |
| Prerelease `alpha.N`, ready for candidate testing | Move to `beta.1`; further fixes stay `beta.N+1`. |
| Prerelease, ready for players | Drop the suffix: `<base>` stable. Promotion is not a bump kind. |
| Prerelease, work no longer fits the base | Open a new base per the kind (pre-`1.0.0`: minor or patch; at or above `1.0.0`: major, minor, or patch), resetting the lower components, then start at `alpha.1` for early work or `beta.1` for candidate work. Never restart the suffix at `.1` on the same base. |
| Stable `X.Y.Z` | Never cut stable directly from stable. Open a prerelease first (§2b local release): patch to `X.Y.(Z+1)-beta.1`, minor to `X.(Y+1).0-beta.1`, major to `(X+1).0.0-beta.1` (at or above `1.0.0` only; before `1.0.0` a breaking delta is a minor, per the kind definitions above). Promote the confirmed beta to stable by dropping the suffix (§3, no new bump). Use `alpha.1` instead of `beta.1` only for early, incomplete work on the new base. |

Worked example, starting from an unpromoted `<base>-beta.1` published
release with a new feature to test locally: the default is
`<base>-beta.2` (suffix only, no ask). A new base is never taken
autonomously: the agent proposes one and confirms it first, and the
kind picks the component - feature or breaking work before `1.0.0`
opens `<X>.(Y+1).0-beta.1` (minor), fix/polish-only work opens
`<X>.Y.(Z+1)-beta.1` (patch). A feature never lands on a patch base,
and a mixed delta takes the highest kind. The agent decides on its
own only when both the kind and the fit are unambiguous; otherwise
it asks, with the options rated against the maintainer's goals.

1. Bump `## Version:` in `MuberX.toc` and `NS.Version` in `Core/Constants.lua`
   together, in the same commit - check 7 of `tools/check.lua` enforces the
   sync and fails if only one moved. Never reuse a released number. During
   prereleases both carry the full suffix (Policy B: `<version>-beta.1`, not
   `<version>`) so the in-game version print shows it; the final release drops
   the suffix.
2. Add a `## <version>` section at the top of `CHANGELOG.md`, newest first.
   The workflow uses that section verbatim as the release body and
   CurseForge imports that body, so the section IS the public
   changelog: write it for players, not for the codebase. For
   prerelease labels without their own section, `tools/package.lua`
   falls back to the base version's section. The section must cover
   everything since the last release players got, but every entry is
   phrased as the player experiences it:
   - Lead with what the player can do or see differently ("You can
     now...", "Requests show..."), never with what the code does.
   - No implementation detail: no packet kinds or field numbers,
     beacons, outbox, TTLs, schema or version internals, module or
     file names, pixel geometry, color tokens, harness or test
     results. Those stay in the commits and specs.
   - Wire or saved-variable impact is mentioned only when it changes
     what the player must do, and then in plain language ("You need
     to install fresh; older versions will not connect."). If there
     is no player-visible consequence, omit the impact entirely.
   - A release with only internal changes gets one plain line saying
     there is nothing player-visible to change, not a list of
     refactors. Each entry is 1-3 lines; if an entry needs a
     technical explanation to make sense, rewrite it as a player
     outcome or drop it. Longer historical entries stay untouched;
     the rule applies to new sections only.
3. Re-run both gates after the bump, then commit as `chore(release):
   <version>` per the Conventional Commits rule in `AGENTS.md` §Git rules;
   releases get no special format.

A local release (§2b) does steps 1-3 exactly like a published one: one
version bump and one `## <version>` changelog section, never one per
iteration. Iterations on a local release (fixes and feedback) commit on
top as ordinary commits and never bump again; they update the existing
section in place whenever they change something player-visible, so the
section always covers everything since the last *published* release.
The section records the net change of the whole release, never a
conversational history of revised decisions: an iteration that
replaces or reverts an earlier one edits or deletes that entry, so
each bullet describes the final behavior, not the path taken to it.
Publishing a confirmed local release (§3) tags the current HEAD, which
includes every iteration commit after the `chore(release)` commit, and
needs no new bump or section: re-run both gates, confirm the section
covers the whole span since the last published release, then tag. A
local release that is superseded before publishing is re-decided
under the §1 split decision (next number on the same base and
channel, or a new base when the work no longer fits it) as a fresh §1 bump,
proposing the classification and asking only when it is ambiguous or
a new base is proposed. Its draft section is merged into
the new one rather than left behind as a second section for the same
span.

## 2. Package smoke test

```bash
lua5.1 tools/package.lua dist                  # final: dist/MuberX-<version>.zip
lua5.1 tools/package.lua dist <version>    # prerelease label
```

- The zip is named `MuberX-<label>.zip`; an empty or missing label falls back
  to the TOC version. The packer self-verifies (`unzip -t` plus exact
  entry-list equality); a failure there is a packaging bug, not a release to
  retry blindly.
- Spot-check `unzip -l dist/MuberX-<label>.zip` (expect the number of
  TOC-listed files plus 4: MuberX.toc itself, README.md, LICENSE, NOTICE;
  that is 21 entries with the current 17-file TOC) and
  `cat dist/release-notes.md` (the intended section, nothing from other
  versions). Read `release-notes.md` as a player would: it is the text
  CurseForge publishes, so it must pass the player-facing wording rule
  in §1 step 2 with no internal jargon.
- `dist/` is git-ignored; never commit it.

## 2a. Seed builds

The default package is always clean: `tools/package.lua` strips
`Core/Seed.lua` and its TOC line. Seed builds exist only for local
releases (§2b), which always enable them; a published package is
always clean, built by the workflow without the switch. Never use an
env var or a TOC switch for it, and never commit the switch.

1. Create the dev-only switch file: `touch tools/seed-build` (an
   empty file; `tools/` is never packaged).
2. Build the seed zip: `lua5.1 tools/package.lua dist <version>` -
   the output ends with `[SEED BUILD]` and carries one extra entry,
   `MuberX/Core/Seed.lua`.
3. Delete the switch file (`rm tools/seed-build`) once the zip is
   installed, so the tree returns to the clean default. The switch
   file is untracked, so the GitHub workflow never sees it.
4. Hard gates, never worked around: `tools/check.lua` check 10 and
   the packager both abort when the switch file is present for a
   non-prerelease version. Seed code ships in prereleases only.

## 2b. Local release (no push, seeds on, installed locally)

Use this when the user asks for a local release or a local release
and playtest. It is the fast verification loop: build the current
local release, install it into the local game client, and let the
user test it without anything leaving the machine.

0. Publish-state check, before any iteration. §2b otherwise forbids
   `gh`, but one read-only lookup decides whether "existing local
   release" is still unpublished: `git tag -l v<version>` and
   `gh release view v<version>` for the TOC version. If the version
   is already tagged or published, it is no longer in flight: bump
   per §1 from the last published release (unpromoted prerelease
   base: same channel, next suffix number only, whatever the kind)
   and start a fresh changelog section, even though this is
   iteration work. Only when the version is untagged and
   unpublished does step 1's no-bump iteration rule apply.
1. Version and changelog per §1, first local release only: bump and
   changelog section, `chore(release)` commit. Iterating on an
   existing unpublished local release: no bump, no new section;
   update the existing section in place if the fix is player-visible,
   and commit the fix as an ordinary commit.
2. Both gates green, `git status` clean on `main` (the switch file
   from step 3 is the only untracked file allowed).
3. Seed build per §2a: `touch tools/seed-build`, then
   `lua5.1 tools/package.lua dist` (label defaults to the TOC
   version). Seeds are always on for a local release; do not ask.
   Confirm the `[SEED BUILD]` output and the extra
   `MuberX/Core/Seed.lua` entry in `unzip -l`.
4. Install into the local client per the muberx-playtest skill §1
   (local-release path): unzip to a temp folder, replace the
   installed `MuberX` folder wholesale, verify `MuberX.toc`,
   `Core/Seed.lua` and the TOC's Lua files are present.
5. Set the auto-seed flag, with the client fully closed (a running
   client clobbers SavedVariables edits on logout; check with
   `cmd.exe /c tasklist /FI "IMAGENAME eq Wow.exe"` or ask):
   `lua5.1 tools/seed.lua "<_forever_>/WTF/Account/SHOXOR/93/Tinks-Ashbourne/SavedVariables/MuberX.lua" seed`.
   The flag (`playtestSeed = true`) makes `Core/Seed.lua` apply the
   seed once on next login. Installing the zip alone never sets it,
   so skipping this step leaves the local release unseeded. If the
   client is open, do not run the tool: tell the user to close it
   and re-run the install, or refresh in-game with `/muberx seed`.
6. Delete the switch file (`rm tools/seed-build`).
7. Do not tag, do not push, do not run `gh`. Report back: the
   version installed, that seeds are on (and whether the flag step
   ran or `/muberx seed` is needed instead), and always the reload
   decision with its reason: a full client restart is required
   when the TOC file set changed since the last installed build
   (a file added or removed, including `Core/Seed.lua` appearing or
   disappearing, or a first install); `/reload` is enough when only
   the contents of already-listed files changed and the TOC file
   list is unchanged. When in doubt, say restart. A flag set by
   step 5 needs a full restart, never just `/reload`.

One local release is in flight at a time. After a local release,
either keep iterating (steps 0-6 again; step 0 decides whether the
version is still unpublished and may still be same-version, same
changelog section) or, when the user confirms it, publish it (§3): the
workflow builds a clean package from the same HEAD, so the seed
build never reaches players.

## 3. Tag and push

Publishing a confirmed local release is the normal §1-§3 flow minus a
fresh bump: tag the current HEAD (the `chore(release)` commit plus
every iteration commit on top of it), after re-running both gates and
confirming the §1 changelog section covers everything since the last
published release. With no local release in flight, do §1 first. If
the TOC version is already tagged, do not tag it again: go back to
§1, bump per the decision table (suffix only on an unpromoted
prerelease base), then tag the new version.

**The tag must point at a commit that contains the current workflow file**:
Actions runs the workflow from the tagged commit, not from `main`. A tag on
an older commit runs the older workflow - or none at all. Tag the local
HEAD, then push the tag first and `main` second.

Push order matters for CurseForge: its webhook listens for `push` events
and builds the newest tag it can see when it handles a delivery. Pushing
`main` first fires a delivery before the tag exists, so CurseForge builds
the previous tag and then dedupes the repeat; pushing the tag first makes
the first delivery build the new release and the `main` delivery a no-op.
The tag push does not need `main` pushed first: GitHub accepts a tag for a
commit that is not on any branch yet, and the workflow checks out the tag.
If the `main` push fails after the tag went out, the release still ships
from the tag; re-push `main` to catch it up.

- Final: `git tag vX.Y.Z && git push origin vX.Y.Z && git push origin main`. The tag version must
  equal the TOC version exactly or the workflow fails.
- Prerelease: `git tag vX.Y.Z-alpha.1 && git push origin vX.Y.Z-alpha.1 && git push origin main` or `git tag vX.Y.Z-beta.1 && git push origin vX.Y.Z-beta.1 && git push origin main` - a `-alpha.N` or `-beta.N` suffix marks the GitHub
  release as a prerelease; CurseForge marks a tag containing `alpha` as
  an alpha file and a tag containing `beta` as a beta file (see the
  channel rule in §1). Under Policy B the TOC and `NS.Version` must already carry
  the same suffix (the §1 bump) before tagging, or the exact-match check
  fails.
- Prerelease numbering: on the same base and channel, each new
  prerelease takes the next suffix number (`beta.1` to `beta.2`);
  moving from `alpha` to `beta` restarts the numbering at `beta.1`;
  promotion drops the suffix. Zip names follow the tag, so artifacts
  never collide. Never re-cut or delete a published prerelease to
  "update" it - cut the next number instead (§6 is only for releases
  that never published or are fundamentally broken).
- A local tag left on the wrong commit from an earlier attempt must be
  re-pointed before pushing: `git tag -f vX.Y.Z HEAD`. That is safe only
  while the tag is unpushed; once pushed, follow §6 instead.

Pushing: `origin` is the SSH remote `git@github.com:Nookyx/muberx.git`,
authenticated by the ssh-agent holding the maintainer's key. `~/.ssh/config`
pins github.com to `~/.ssh/id_ed25519` (`IdentitiesOnly yes`) and GitHub's
host keys are already in `known_hosts`. Check the agent before pushing:
`ssh-add -l` must list the key. If the ssh-agent is not running, the key is
not loaded, or a push fails with `Permission denied (publickey)`, stop and
ask the user to load the key via their `sshkey` alias
(`alias sshkey='ssh-add ~/.ssh/id_ed25519'`), then retry the push. Do not
switch the remote back to HTTPS.

## 4. Monitor and verify

```bash
gh run list --workflow=release.yml --limit 5   # find the run for the tag
gh run watch <run-id> --exit-status            # block until it finishes
gh run view <run-id> --log-failed              # only on failure
```

On success, verify what was published:

```bash
gh release view <tag> --json tagName,name,isPrerelease,assets \
  --jq '{tag:.tagName,name,isPrerelease,assets:[.assets[].name]}'
```

Expect exactly one asset `MuberX-<version[-suffix]>.zip`; `isPrerelease` is
true only for suffixed tags. CurseForge imports the release through its
webhook automatically - there is no step here. If the file never appears on
CurseForge, the cause is CurseForge-side (project Settings → Webhooks).

## 5. Dry run without publishing

After any change to the workflow or the packager, exercise it before tagging
a real release:

```bash
gh workflow run release.yml                  # workflow_dispatch
gh run watch <run-id> --exit-status
gh run download <run-id> -n MuberX-package    # the zip, without publishing
```

Manual runs skip the tag check and the publish step and upload the zip as
the `MuberX-package` artifact.

## 6. Retrying a failed release

A failed run is usually a gate failure or a tag/TOC mismatch - nothing was
published. Fix forward on `main`, then re-trigger:

```bash
git tag -d <tag> && git push origin :refs/tags/<tag>
git tag <tag> <fixed-commit> && git push origin <tag>
```

If a release was created but is wrong (bad assets, wrong prerelease flag):

```bash
gh release delete <tag> --cleanup-tag   # deletes the release and remote tag
git tag -d <tag>                         # deletes the local tag
# fix, then re-tag and push as above
```

Deleting and re-pushing the tag re-triggers the workflow - that is the point.
For a *published* prerelease, prefer cutting the next number on the
same channel (§3) over deleting it; never delete or re-tag a public release without the
maintainer's approval.

## Hard rules

- The workflow is the single publisher. Never `gh release create` from this
  machine unless the maintainer explicitly approves it as an emergency
  fallback; if approved, mirror the workflow exactly: zip
  `dist/MuberX-<tag-version>.zip`, `--prerelease` for suffixed tags, the
  CHANGELOG section as the notes file.
- Never tag a commit that predates a workflow fix (§3).
- Never bump only one of TOC / `NS.Version`, and never ship a version
  without its CHANGELOG section.
- Only push tags of the form `v<version>`, `v<version>-alpha.N`, or
  `v<version>-beta.N`; any other suffix fails the workflow or imports
  as a stable `release` on CurseForge.
- Never re-cut a published tag: a new prerelease for the same base and
  channel takes the next suffix number (`beta.1` to `beta.2`), per §3.
- A local release (§2b) never tags, pushes, or runs `gh`, and always
  ships with seeds; a published package is always clean. One local
  release is in flight at a time: iterations never bump the version
  or add a second changelog section.