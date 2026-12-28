---
name: "muber-release"
description: "Use when releasing or pre-releasing Muber: version bump, CHANGELOG section, gates, package smoke test, tagging, pushing, and verifying the GitHub release workflow and CurseForge import with gh. The tag-triggered workflow is the publisher; this skill is the cockpit around it."
---

# Muber release

Release Muber from this machine. `.github/workflows/release.yml` (triggered
by `v*` tag pushes) is the single publisher: it verifies the tag against the
TOC version, runs both gates, packages the TOC-listed runtime files, and
creates the GitHub release. CurseForge then imports it through its repository
webhook. This skill is the cockpit: it prepares, tags, pushes, and verifies.

Do NOT create releases with `gh release create` directly unless the workflow
is broken and the maintainer explicitly approves the fallback.

## 0. Preconditions

- This skill is the release process: `AGENTS.md` §Release process points
  here. Read the Hard rules at the bottom of this file before tagging.
- `git status` clean, on `main`, and `main` contains everything to ship.
- `gh auth status` succeeds and `gh api repos/Nookyx/muber --jq .full_name`
  returns the repository (gh covers the API and release verification).
- Git transport is SSH (§3 carries the full procedure): confirm now that
  `ssh-add -l` lists the maintainer's key; if it does not, get the key
  loaded before starting the release.
- Both gates pass locally: `lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`.

## 1. Version and changelog

1. Bump `## Version:` in `Muber.toc` and `NS.Version` in `Core/Constants.lua`
   together, in the same commit - check 7 of `tools/check.lua` enforces the
   sync and fails if only one moved. Never reuse a released number. During
   prereleases both carry the full suffix (Policy B: `<version>-`, not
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

## 2. Package smoke test

```bash
lua5.1 tools/package.lua dist                  # final: dist/Muber-<version>.zip
lua5.1 tools/package.lua dist <version>    # prerelease label
```

- The zip is named `Muber-<label>.zip`; an empty or missing label falls back
  to the TOC version. The packer self-verifies (`unzip -t` plus exact
  entry-list equality); a failure there is a packaging bug, not a release to
  retry blindly.
- Spot-check `unzip -l dist/Muber-<label>.zip` (expect the number of
  TOC-listed files plus 4: Muber.toc itself, README.md, LICENSE, NOTICE;
  that is 21 entries with the current 17-file TOC) and
  `cat dist/release-notes.md` (the intended section, nothing from other
  versions). Read `release-notes.md` as a player would: it is the text
  CurseForge publishes, so it must pass the player-facing wording rule
  in §1 step 2 with no internal jargon.
- `dist/` is git-ignored; never commit it.

## 2a. Seed builds (local only, chat-stated)

The default package is always clean: `tools/package.lua` strips
`Core/Seed.lua` and its TOC line. A seed build exists only when the
maintainer explicitly states in chat that a beta build should
contain seeds. Never create the switch on your own judgment, never
use an env var or a TOC switch for it, and never commit the switch.

1. Create the dev-only switch file: `touch tools/seed-build` (an
   empty file; `tools/` is never packaged).
2. Build the local seed zip: `lua5.1 tools/package.lua dist <version>`
   - the output ends with `[SEED BUILD]` and carries one extra entry,
   `Muber/Core/Seed.lua`. Install this zip locally per the
   muber-playtest skill §1.
3. Delete the switch file (`rm tools/seed-build`) once installed, so
   the tree returns to the clean default. The switch file is
   untracked, so the GitHub workflow never sees it: the published
   release is always clean. Seed builds are local playtest builds
   only, never published.
4. Hard gates, never worked around: `tools/check.lua` check 10 and
   the packager both abort when the switch file is present for a
   non-prerelease version. Seed code ships in prereleases only, and
   only when the maintainer asked for it in chat.

## 3. Tag and push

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
- Prerelease: `git tag vX.Y.Z-<suffix> && git push origin vX.Y.Z-<suffix> && git push origin main` - anything after the first dash
  (`-alpha`, `-beta`, `-`, `-`, …) is accepted and marks the GitHub
  release as a prerelease; CurseForge marks tags containing `alpha`/`beta`
  as beta files. Under Policy B the TOC and `NS.Version` must already carry
  the same suffix (the §1 bump) before tagging, or the exact-match check
  fails.
- Prerelease numbering: each new prerelease for the same base version takes
  the next suffix number (`-beta` → `-` → `-`); moving to a
  later channel (`-alpha` → `-beta` → `-`) needs no number. Zip names
  follow the tag, so artifacts never collide. Never re-cut or delete a
  published prerelease to "update" it - cut the next number instead (§6 is
  only for releases that never published or are fundamentally broken).
- A local tag left on the wrong commit from an earlier attempt must be
  re-pointed before pushing: `git tag -f vX.Y.Z HEAD`. That is safe only
  while the tag is unpushed; once pushed, follow §6 instead.

Pushing: `origin` is the SSH remote `git@github.com:Nookyx/muber.git`,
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

Expect exactly one asset `Muber-<version[-suffix]>.zip`; `isPrerelease` is
true only for suffixed tags. CurseForge imports the release through its
webhook automatically - there is no step here. If the file never appears on
CurseForge, the cause is CurseForge-side (project Settings → Webhooks).

## 5. Dry run without publishing

After any change to the workflow or the packager, exercise it before tagging
a real release:

```bash
gh workflow run release.yml                  # workflow_dispatch
gh run watch <run-id> --exit-status
gh run download <run-id> -n Muber-package    # the zip, without publishing
```

Manual runs skip the tag check and the publish step and upload the zip as
the `Muber-package` artifact.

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
For a *published* prerelease, prefer cutting the next suffix number (§3)
over deleting it; never delete or re-tag a public release without the
maintainer's approval.

## Hard rules

- The workflow is the single publisher. Never `gh release create` from this
  machine unless the maintainer explicitly approves it as an emergency
  fallback; if approved, mirror the workflow exactly: zip
  `dist/Muber-<tag-version>.zip`, `--prerelease` for suffixed tags, the
  CHANGELOG section as the notes file.
- Never tag a commit that predates a workflow fix (§3).
- Never bump only one of TOC / `NS.Version`, and never ship a version
  without its CHANGELOG section.
- Only push tags of the form `v<version>` or `v<version>-<suffix>`; any
  other shape fails the workflow or confuses CurseForge.
- Never re-cut a published tag: a new prerelease for the same base version
  takes the next suffix number (`-beta` → `-`), per §3.