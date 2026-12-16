# References

External reference docs, copied verbatim. They are reading material, not
Muber rules — `AGENTS.md` at the repository root remains the single source of
truth. Pointers from the steering files:

- `taint-and-combat.md` — measured taint and combat-lockdown behavior on the
  live WoW Forever client; backs the lockdown deferral pattern in
  `Core/Net/Transport.lua`.
- `secret-values.md` — measured behavior of secret values (aura cooldowns,
  and friends); backs the "confirm before use" guard rule for modern APIs.
- `review-checklist.md` — a pre-release review gate matching Muber's release
  checklist.
- `testing-gates.md` — offline gate methodology, including the `check_addon.py`
  and `stub.lua` prior art for Muber's future `tools/check.lua` /
  `tests/run.lua` harness. (Those two paths refer to the upstream repo, not
  to Muber.)

## Attribution

These four files come from the wow-forever-addon-creator project:
https://github.com/toresoysal/wow-forever-addon-creator (commit
`832b5502b9bea7b8c7a93310b6b35fe51c721dec`, 2026-11-26), path
`skills/wow-forever-addon-creator/references/`.

Upstream is MIT-licensed:

> MIT License
>
> Copyright (c) 2026 Devsoy
>
> Permission is hereby granted, free of charge, to any person obtaining a copy
> of this software and associated documentation files (the "Software"), to deal
> in the Software without restriction, including without limitation the rights
> to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
> copies of the Software, and to permit persons to whom the Software is
> furnished to do so, subject to the following conditions:
>
> The above copyright notice and this permission notice shall be included in all
> copies or substantial portions of the Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
> IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
> FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
> AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
> LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
> OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
> SOFTWARE.

Muber itself is GPL-3.0-only (see the repository `LICENSE` and `NOTICE`); the
MIT-licensed reference docs here remain documentation and are not linked into
the addon at runtime.