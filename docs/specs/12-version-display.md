# Item 12: Version display suffix

Status: decided. The user chose to carry the prerelease suffix in the TOC
and `NS.Version` during betas (Policy B).

## Requirement

The in-game version print currently shows only `0.11.0` while the release
is `v0.11.0-beta.4`. The user asks whether the beta suffix should be shown.

## Current behavior (grounded)

- `Core/Constants.lua:10`: `NS.Version = "0.11.0"` (no suffix).
- `Muber.toc`: `## Version: 0.11.0` (no suffix; the version-sync check in
  `tools/check.lua:288-302` enforces TOC == NS.Version).
- The tag `v0.11.0-beta.4` exists; the workflow packages
  `dist/Muber-<tag-version>.zip` from the tag, so the zip name carries the
  suffix but the addon's internal version does not.
- Release process (AGENTS.md): prerelease tags take suffixes
  (`-beta`, `-beta.2`, ...); the final release drops the suffix. The TOC
  version is the BASE version, and the suffix lives only in the tag.

## Analysis

Two coherent policies:

### Policy A: Keep the TOC/NS.Version suffix-free; show the tag suffix at runtime (recommended)

- The TOC and `NS.Version` stay `0.11.0` (base version); the suffix is a
  release-tag concern, not an addon-data concern. This matches the existing
  release process and the version-sync check without changes.
- At runtime, print the suffix when a prerelease is detected. Detection
  options, in order of preference:
  1. Read the version from the addon metadata the client already has:
     `C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version")` returns the TOC
     version (still suffix-free), so this does NOT give the suffix. Not
     viable alone.
  2. Add a build-time stamp: the release workflow (or `tools/package.lua`)
     writes the tag suffix into a generated file or a constant override
     before packaging. Requires a TOC-listed generated file or a
     `.pkgmeta`-aware injection; more moving parts.
  3. Simplest: accept that the internal version is the base version and
     print `0.11.0` always; the suffix is visible in the zip name and the
     GitHub release. (This is Policy C below.)

### Policy B: Put the full version (with suffix) in the TOC and NS.Version for prereleases

- Bump TOC and NS.Version to `0.11.0-beta.4` for each prerelease. The
  version-sync check passes (both carry the suffix).
- Cons: the release process says prerelease suffixes mark the GitHub
  release, and published prereleases are never re-cut; carrying the suffix
  in the TOC means every beta needs a TOC edit plus a commit, and the
  workflow's version-match check (tag base must match TOC version) already
  tolerates the suffix, so this is workable but adds friction per beta.

### Policy C: Always print the base version (status quo)

- Zero change. The user sees `0.11.0` in game; the suffix is only in the
  download name and release page.

## Recommendation

Ask the user. If they want the suffix visible in game with minimal
friction, Policy B is the honest way (TOC carries the suffix during
prereleases, final release drops it). Policy A option 2 (build stamp) is
the most machinery for the least payoff and is not recommended.

Rate against goals: B 7/10 (suffix visible, small process cost per beta),
C 5/10 (no change, user asked for a decision), A 3/10 (complex, low
payoff).

## Decision (user, this session)

Policy B: during prereleases, carry the full suffix in both `Muber.toc`
(`## Version:`) and `NS.Version` (e.g. `0.11.0-beta.4`); the version-sync
check enforces they match. Drop the suffix for the final release. The
in-game version print reads `NS.Version`, so it shows the suffix
automatically. No build stamp, no extra machinery.

## Test plan

- Policy B: version-sync check already enforces TOC == NS.Version; add a
  test that the version print includes whatever `NS.Version` holds (it
  already does; verify the print path reads NS.Version, not a hardcoded
  string).
- No code change under Policy C.

## Out of scope

- The GitHub release page naming (workflow-owned).
- CHANGELOG version headings (release-process owned).

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` must both pass.