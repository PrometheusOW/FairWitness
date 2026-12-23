# Working on Fair Witness

The release is one Luau file with the local modules bundled in dependency order. The game requires the existing VISE Luau host. Node and the test harness are for development only.

## Build and check

From the project directory with Node.js and pnpm installed, run the following in PowerShell.

```powershell
pnpm install --frozen-lockfile --ignore-scripts
pnpm test
pnpm verify
```

`node tools/build.mjs` generates `dist/scripts/FairWitness.luau`. Edit the files under `src` to change the build. The generated copy in `dist` is replaced on each build. Tests execute the Luau logic with a simulated host and run a smoke test with the unmodified distributable. They do not execute the game or any third-party game loader.

To check the target profile and a previously installed copy, substitute the actual VISE root as needed.

```powershell
$vise = 'C:\Path\To\VISE'
$profileFile = Join-Path $vise 'profiles\natives.1.0.2.1.json'
$installedScript = Join-Path $vise 'scripts\FairWitness.luau'
node tools/verify.mjs $profileFile $installedScript
node tools/test.mjs $installedScript
./tools/status.ps1 -ViseRoot $vise
```

The read-only status command compares the current script with the workspace build, checks profile names and summarizes recent Fair Witness log messages. It shows the first successful scene and the latest status and 911 replies since the last reload. A subtitle or tip means VISE returned a handle. Only a visual check confirms the player saw the message. The log describes the last observed state and may outlast a game session.

The comparison expects an unmodified file. Custom settings in the installed copy will make the byte comparison fail. The profile check confirms availability by name. It cannot certify native behavior, arguments or effects. Run `./tools/package.ps1` to repeat the offline tests and build the ZIP. Supplying `-ProfileFile $profileFile` also checks names in the local profile.

## Control checks on VISE 0.9.7

On build 1.0.2.1 the control flag can remain false while the player walks in story free roam. If that bit is false, Fair Witness requires an active player, a matching local player handle, a player-controlled character, a rendering gameplay camera, a visible screen and no teleport in progress. A missing result keeps the mod paused. The checks for loading, missions, character changes, cutscenes, death, incapacitation and networked players still apply. The secondary checks are a proxy for gameplay and may miss a scripted loss of control outside a mission.

## Code map

| File in src | Purpose |
|---|---|
| Config.luau | Player options and sample limits |
| Native.luau | Native signatures, error handling and immediate copy of the nearby-pedestrian array |
| World.luau | Health changes, actor identities, witness sight, aimed threats and the short history of impacts |
| Policy.luau | Evidence, incident tracking, individual officer assignments, statements, phone requests and loss of sight |
| Actions.luau | Explicit set of game actions, including a final check for an associated complaint |
| Memory.luau | Bounded recognition records, expiry and reconciliation |
| Interface.luau and Hud.luau | In-game prompts and phone contact with subtitle and optional overlay fallbacks |
| Host.luau | Lifecycle, story guards, input, event queue, persistence and post-request checks |

The release does not read or alter story save files. It uses VISE storage. The only array read uses the checked VISE read function to copy the nearby-pedestrian result returned by the native in the current tick. The result address is never saved.

## Optional incident facts

A trusted story script can publish to `fairwitness.evidence.v1` through the VISE event bus. No extra source is required for ordinary fights, threatened civilians, vehicle theft or accident detection. The following extra facts are useful for scripted story events in otherwise free-roaming scenes.

| Payload field kind | Meaning and other fields |
|---|---|
| `discovery` | Someone discovered the scene. The message creates no suspect. |
| `theft` | The provider observed the player taking property, such as cash from a till. This blocks an otherwise eligible correction. |
| `standDown` | The actor in `by` has stopped threatening people. |
| `footage` | Set `by` to the aggressor. Only `complete = true` after the defense can corroborate an existing case. Never set it based on the final shot alone. |
| `sighting` | `who` identifies the observer, `by` the observed aggressor. Both must still be in the scene with line of sight. |

Pass handles as 32 hex digits in byte order so the payload survives JSON serialization. Never store these handles for a later game session. The table below illustrates a partial recording, which cannot clear a case.

```lua
local function hexHandle(handle)
    local bytes = {}
    for i = 1, 16 do
        bytes[i] = string.format("%02x", string.byte(handle, i))
    end
    return table.concat(bytes)
end

-- In a provider that already knows which live actor was recorded
vise.events.emit("fairwitness.evidence.v1", {
    kind = "footage",
    by = hexHandle(aggressor),
    complete = false,
})
```

## Target references

The script uses the [VISE modding guide](https://github.com/letilav0/VISE/blob/v0.9.7/docs/modding-guide.md), [game UI reference](https://github.com/letilav0/VISE/blob/v0.9.7/docs/game-ui-framework.md), the installed 1.0.2.1 VISE native map and the [community native catalog](https://github.com/ragetools/vi-natives). Community function signatures are provisional. Treat the live checks in [PLAYTEST.md](PLAYTEST.md) as release validation still to do.
