-- User options. The same block appears at the top of the distributable.
return {
    -- Start in live single-player mode. Set observeOnly for a HUD-only trial.
    observeOnly = false,
    enabled = true,
    gamepad = true,
    -- Number row, independent of VODKA's function keys and number pad.
    keys = { call = "6", explain = "7", witness = "8", leave = "9", status = "0" },
    -- VODKA uses U/O + numbers to control partial trigger pressure.
    ignoreWhileHeld = { "U", "O", "ALT", "CTRL", "SHIFT" },
    sample = 0.125, scanLimit = 20, scanRadius = 48,
    memoryDays = 7, reunionHours = 6, maxMemories = 48,
    -- Change the slot for a separate playthrough. VISE storage is per script.
    saveSlot = "story1",
    -- Optional community integrations can send corroborated reports and evidence.
    eventName = "fairwitness.evidence.v1",
}
