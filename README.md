![Fair Witness](https://raw.githubusercontent.com/PrometheusOW/FairWitness/main/assets/fair-witness-banner.png)

# Fair Witness

[Download the mod](https://github.com/PrometheusOW/FairWitness/releases/latest) · [Player checks](PLAYTEST.md) · [Source and testing](https://github.com/PrometheusOW/FairWitness/blob/main/DEVELOPMENT.md)

**Experimental story-mode mod • v0.1.1 • GTA VI build 1.0.2.1 • VISE 0.9.7**

If a stranger punches you and you knock them down, back away and let the scene settle. An officer who saw the fight can accept your defense immediately. If a patrol arrives late, choose **Explain** or **Ask a witness**. The officer can give a warning for a minor fight with no corroboration. An unconfirmed shooting stays open.

Fair Witness leaves police difficulty settings alone. Police speed, accuracy, pursuit tactics, star thresholds and search timers stay under the game's control. The mod does change how nearby officers respond to a witnessed incident and which last sighting it submits when police lose track.

## Start here

Use the existing VISE setup in offline story free roam. The only required mod file is `scripts/FairWitness.luau`. If it is already in your VISE scripts folder, do not install a second copy. Otherwise, with the game closed, copy that one file into the existing scripts folder. Start the game as usual, wait until you can walk around and press **0**.

If VISE picks up the file while the game is already running, it starts in standby. Press **0** once in free roam to activate it, or let it start on the next launch. Standby performs no game scans or police actions.

Use the **top number row**. Fair Witness leaves the function keys to VODKA. Number shortcuts are ignored while you hold U, O, Alt, Ctrl or Shift, so you can still adjust trigger pressure.

The ready notice and **Free roam** status are the first live checks. No external overlay is required. The mod pauses during missions, cutscenes, loading, character switches and loss of player control. It skips a scene if it cannot read the necessary game data. Use this build only with its intended single-player runtime.

| Action | Keyboard | Controller |
|---|---|---|
| Request police assistance | **6** or the in-game 911 contact | Hold View/Back + D-pad Up |
| Explain, apologize or request surrender, according to the prompt | **7** | Hold View/Back + D-pad Right |
| Ask a witness | **8** | Hold View/Back + D-pad Left |
| Decline, walk away or cancel | **9** | Hold View/Back + D-pad Down |
| Check mode, nearby people, skipped actions and unavailable functions | **0** | Keyboard only |

You can also select an answer on a game prompt. **Questioning is voluntary.** Only the separate surrender prompt can request hands up. Confirm within four seconds while the same officer is nearby and can see you. This may lead to arrest. Declining a question doesn't cancel a wanted level. The game can still arrest you independently.

## What changes in play

| Situation | What Fair Witness does |
|---|---|
| A pedestrian attacks you | Records the opening hit and looks for people who saw both the attack and your response. A nearby available officer can act against the attacker even if you never hit back. |
| A robbery or shootout | Checks which person was threatening whom. A victim who saw the intervention can vouch for you after you stop. If two people shoot at once and the opening is unclear, the mod withholds judgment. |
| Several aggressors | Tracks each person separately. Available officers can take different suspects. An observed shooter gets priority. Aiming alone can prompt an arrest attempt. |
| A new offense | Hitting a bystander, using a gun in response to an unarmed punch, striking someone already down, or stealing a vehicle can invalidate the defense. |
| Bumping or crowding someone | A brief warning gives you room to move away or apologize. Repeated provocation can create a grudge. A close phone camera can draw a warning from a nearby officer. Scripted encounters stay under game control. |
| A car pushes yours into a pedestrian | Checks vehicle movement, the order of impacts, witnesses and the actual injured person. A witness who missed the shove cannot confirm it. A bystander on foot needs a linked complaint and an officer who saw the other driver. |
| You call 911 | An available officer can approach. With a recent identified threat and no free officer, the mod can request one on-foot response. The game can decline. A call alone proves nothing. This is entirely in-game. |
| A report arrives without a clear source | Distinguishes local police sight, witness activity and a report with no confirmed local eyewitness. An unidentified report supplies no new suspect to the mod. |
| Police lose track of you | For the same active incident, the mod submits a recent location where an officer saw you. It sends this once when contact breaks and never substitutes your hidden position. |
| You meet someone again | Returning characters can remember a fight, a carjacking, a threat, a shove or a rescue. Apologize, leave or let the grudge fade. Someone you helped may speak up if they actually witnessed a later defense. |

## How to read an outcome

**Account accepted** means the mod's review supports you. It can ask the game to correct a new local complaint tied to the exact person involved. It checks all three incident slots, skips overlapping cases and never clears all stars. A warning can qualify only for a one-star minor offense. Supported corrections are limited to at most three stars. If the same wanted case is still active after the request, **Report still active** appears. Follow the game's actual police prompts and wanted display.

An unobserved event, a hidden victim, a missing actor or an older report can leave the game outcome unchanged. Detection covers up to 20 nearby people within 48 metres at around eight samples per second. It estimates sight from facing and line of sight. Brief events can be missed. The mod recognizes a robbery from observed threats and damage. Exact cash-register theft, explicit surrender signals from other scripts and complete security footage require a compatible event source. No such source is bundled.

## Options, memory and removal

The options are at the top of the installed `FairWitness.luau` file. Close the game before editing.

- Set `observeOnly = true` to preview decisions without police tasks, corrections or search changes. The UI remains active and preview memories are stored separately.
- Set `enabled = false` to disable the script. You can also change the keys or set `gamepad = false` if a shortcut conflicts with your other controls.
- By default a character must leave and return after six in-game hours. Records expire after seven in-game days. The mod keeps up to 48 records. Only stable character identities can be restored across sessions. A lookalike cannot inherit a grudge just by sharing a model.
- The memory key defaults to `saveSlot = "story1"`. Change it for a separate playthrough. VISE stores data per script, independently of the game's save files.
- To uninstall, close the game and move `FairWitness.luau` out of the watched scripts folder. To reset its memories, also move `scripts/.data/FairWitness.json` if present. Leave the other scripts and their data in place.

## Verification

The packaged script passed offline checks using a simulated VISE host. All required native names appear in the 1.0.2.1 profile. **Live police outcomes still need playtesting.** Start with [the short playtest guide](PLAYTEST.md).
