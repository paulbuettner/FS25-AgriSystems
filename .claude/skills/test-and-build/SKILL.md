---
name: test-and-build
description: Run Lua syntax checks, all model and engine-stub tests, and build both FS25 mod ZIPs. Use after changing Lua, XML, translations or the build script, and before every commit.
---

1. Run the commands from the "Commands" section of `CLAUDE.md`. All of them must pass.
2. On failure, fix the cause. Do not weaken assertions or build checks to get green.
3. For a bug fix in engine-facing code, add an assertion to `Testing/Model_Tests/Run_Engine_Stubs.lua` that fails without the fix. For model logic use the matching `Run_*.lua`.
4. The ZIPs land in `Releases/` and are ignored by git. Offer them to the user for an in-game test.
5. Report what passed and what still needs the real game (see `Testing/Runtime_Validation_Checklist.md`).
