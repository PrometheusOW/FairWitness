# Fair Witness • First playtest

Use a separate story save for testing. Start on build 1.0.2.1 with the usual VISE runtime, in free roam, with no pending crime. Keep the same character and location when comparing outcomes. These are expected results for testing. Live police behavior still needs verification.

## Start with the controls

1. Walk outside and tap **0** on the top row with no modifiers held. Look for **Free roam** and a count of nearby people. If you see **Observe only**, police tasks and corrections are disabled. The count can be zero on an empty street.
2. Tap **6** while the status message is visible. Look for a new **911** message in its place. With no threat or free officer, expect **No unit sent**. A second call within 12 seconds should display a cooldown message. You can also try the in-game **911** contact.
3. Enter a mission or switch characters. The previous scene should be discarded. Check **0** again in free roam.

## Compare the same incident under different conditions

| Test | First run | Change one thing | What to check |
|---|---|---|---|
| Unprovoked fight | Let a pedestrian attack while a patrol faces both people. Back away. | Defend yourself and stop after the knockdown. | Does the officer address the attacker? Does the mod accept a witnessed defense and does the game actually close the complaint? |
| Late officer | Let a civilian see the full fight, with the officer arriving at the end. Use **8**. | Let the witness see only the final blow. | Only a full witness should back you. **7** can still give a warning for a minor fight. Neither choice should raise your hands. |
| Armed rescue | In a free-roam hold-up, stop the threat, lower the weapon and let the victim speak. | Repeat while the victim cannot see the rescue. | Without a confirming officer or witness, an unverified shooting stays open. Check the wanted display separately from the account message. |
| Extra offense | Help someone and step back. | Commit a separate vehicle theft before review. | The new offense should block the correction. No previous crime should disappear. |
| Surrender | At one or two stars, stand still on foot near a visible officer. When prompted, press **7** once, then **9**. | Request again and confirm with **7** or the game choice. | Only confirmation should request hands up. The game decides the arrest. |
| Chain crash | Observe a vehicle shoving yours into someone. | Repeat with an officer seeing only the second impact. | The final impact alone cannot establish the shove. Check for an eyewitness or an open report. |
| Lost sight | Break sight at a recognizable corner and hide. | Break sight at the same corner and choose another hiding place. | The mod should submit the same recent visible position for each run. The game may still search other places. |
| Returning NPC | After a dispute with a recurring character, leave and return at least six in-game hours later. | Apologize, leave and return again. | A stable identity may recall the actual event. A grudge alone should never produce a police accusation. |

## If something differs

Record the incident, starting stars, who could see the first act, the exact message, the final wanted display and the **0** counters. A skipped request means the mod withheld an action or the game rejected one. An unavailable function means a native call failed repeatedly. In `vise.log`, look for `Fair Witness: scene ready`, then `Fair Witness: status /` and `Fair Witness: call /`. The last part of each reply indicates which display method accepted it. A standby line alone confirms only that VISE loaded the file. There is no need to share a game save.

For a comparison without any mod actions, switch to `observeOnly = true` in the script and restart. For a completely unmodified comparison, close the game and move this script outside the scripts folder.
