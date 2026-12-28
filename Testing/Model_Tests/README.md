# Pure Lua model tests

These test scripts run without GIANTS Engine and do not certify FS25 integration.

From the repository root, with Lua 5.1 or a compatible Lua interpreter:

    lua Testing/Model_Tests/Run_Spray_Hygiene.lua
    lua Testing/Model_Tests/Run_Farm_Biosecurity.lua
    lua Testing/Model_Tests/Run_Engine_Stubs.lua

`Run_Engine_Stubs.lua` loads the engine-facing scripts against minimal stubs and checks save/load, stream layout, cleaning requests and registration. The other scripts load the pure model files directly. None of them prove behavior in the real game, on dedicated servers or with other mods.
