# The gate fails on a C stub's POSIX-only header or call outside a Windows guard

A tool's release builds it for Windows on GitHub's runners (ADRs 0018 and 0019), and no host here builds it for Windows before a cut. On 2026-12-22 three tools' Windows releases failed on a C stub that included a POSIX-only header with no `_WIN32` guard: trot-cli's `service/group.c` (`spawn.h`, no release published from v0.1.33 until it was guarded), simhangar's `service/process.c` and tide-xcode's `service/become.c` (`sys/wait.h`). Each was found only when the release workflow ran.

So the gate, tide-cli's and a tool's, runs `scripts/posix-only.sh`, a skeleton file, after `moon check`. It reads every `.c` and `.h` outside `_build`, `.mooncakes`, `node_modules` and dot-directories. Each POSIX-only header the file includes, and each POSIX-only function it calls, fails the gate, named by file and line, unless an enclosing block is one Windows' build skips: `#ifndef _WIN32`, an `#if` with `!defined(_WIN32)` and no `||`, or an `#elif` or `#else` after a branch for `_WIN32` alone. The fix it names: put the code inside such a block and give Windows its own branch under `#else`.

## Considered Options

- **Fix each tool when its release fails**: what happened three times in one day, each costing a cut.
- **Build for Windows before a cut**: no host here runs Windows.
- **Run the check in `tide-cli doctor`**: doctor runs when an agent asks, while the gate runs on every landing.
