# PALE ATLAS — SPEC (source of truth)

Update this file FIRST when scope changes; HANDOFF.md says where work stopped.
Requested by Parvez (@haenemn) 3 Dec 2026: an ORIGINAL NieR-style action RPG ("go original with the stories too",
msg 36244), developed overnight until 08:00 on 4 Dec, "storyline and game", plus music "Yoko Taro-esque" (msgs 36246/36247).

## Hard rules
- **Original only.** No names, characters, places, plot beats, lore terms, UI, models, textures, sounds or music from
  NieR, Drakengard or any other game. NieR is a reference for *feel and genre mechanics* only (third-person
  hack-and-slash + magic + bullet-hell enemy shots, camera perspective shifts, melancholy tone, multiple routes/endings).
  Music may share a *style* (acoustic, melancholic, layered, wordless/invented-language vocals) but never melodies,
  chord loops or lyrics of real songs.
- **Assets**: made by us (code/procedural/CSG/primitives) or CC0 (Kenney, Quaternius, Poly Haven, OpenGameArt CC0).
  Record every external asset in CREDITS.md (author, URL, licence). No Mixamo/Adobe sign-ups, no paid services, no sats4ai.
- **Engine**: Godot 4.7.2 (official arm64 build at /work/godot/bin, `godot` on PATH), renderer *Compatibility*
  (WebGL2). Web export without threads (GitHub Pages has no COOP/COEP headers).
- **Deploy**: `tools/deploy_web.sh` (runs `tools/check.sh`, exports, pushes `gh-pages`). Pages:
  https://sekrekorporat.github.io/pale-atlas/ (~1 min after push). The Actions workflow is in tools/ci/pages.yml but
  can't be pushed: the bot's GitHub token lacks the `workflow` scope.
- **Every session**: `tools/check.sh` must pass before deploy; commit + push often (runs can be cut off by plan
  limits); update HANDOFF.md at the end.
- Controls must work on keyboard+mouse AND gamepad; touch is a later nice-to-have (P3+).

## Phases and acceptance checks

### P0 Setup — DONE 3 Dec 2026
- [x] Godot 4.7.2 headless runs on this aarch64 machine; `--import` and Web export work (export ~7 s).
- [x] Repo with SPEC, HANDOFF, docs/STORY.md, README.
- [x] Minimal project: capsule player, third-person orbit camera (mouse + right stick), jump, test level.
- [x] Web build on GitHub Pages loads (index.html, .wasm, .pck all 200).
- [x] tools/check.sh: headless import + 300-frame smoke run fails on any SCRIPT ERROR.

### P1 Combat feel — FIRST PASS DONE 3 Dec 23:10 (session 0); tuning + gaps open, see below
Status: C1–C8 implemented in a first pass, `game/tests/combat_test.tscn` (18 checks) and `arena_test.tscn` pass;
extras: perfect evade, dodge afterimages, death shards, enemy wind-up telegraphs, waystone checkpoint + kindling. Open gaps:
dodge cooldown 0.12 s and stick-flick switch added 23:15; waystones now set respawn + heal (C7, 23:25), swing is a rotating box blade + arc trail with procedural lean/bob (no skeletal animation), feel not yet tuned by eye
on a real GPU. Numbers live in the `LIGHT`/`HEAVY` tables at the top of `player.gd`.
G1 (4 Dec 00:50–01:10) closed these gaps: [x] readable telegraphs (hare lunge lane on the ground that fills in and
follows the aim; smudge warning ring that shrinks in 0.45 s, colour = next pattern: white fan / grey mixed ring /
violet dark spiral), [x] hit reactions (squash-and-recoil punch on every hit; a strong hit, knockback >= 9 = light
finisher or heavy, breaks a hare wind-up with a "break" text), [x] pause menu (Esc / pad Start or pointer-lock loss:
Resume, Return to the last waystone, controls list; focus on Resume for pads). `game/tests/feel_test.tscn` (10 checks).
Still open: by-eye tuning on a real GPU (SwiftShader runs ~2 fps). Skeletal animation: done for Teo in P5 A1.
- C1 Player state machine: idle/run/jump/fall/attack/dodge/hurt/dead, readable in code (`player.gd` or `player_states/`).
- C2 Light combo (3 hits, X / left click) and heavy attack (Y / right click) with wind-up, active frames, recovery;
  hit-stop (~60 ms) and camera shake on hit; attacks can be chained within an input buffer window (~0.25 s).
- C3 Dodge (B / Shift) with i-frames (~0.3 s), stamina-free, short cooldown; dodge cancels attack recovery.
- C4 Lock-on (R3 / middle click / Tab): nearest enemy in view; camera frames player+target; flick to switch.
- C5 Magic: ember shot (RB / E) homing-lite projectile with cooldown.
- C6 Enemy "chalk hare" (melee chaser) and "smudge" (turret that fires glyph-shot patterns). Glyph-shot: WHITE
  shots can be destroyed by melee, DARK shots must be dodged. Patterns: fan, ring, spiral.
- C7 Health for player and enemies, damage numbers or flashes, death + respawn at last waystone.
- C8 A combat arena scene to test all of the above; a headless test scene (`game/tests/`) prints PASS after
  simulating: an attack damages an enemy, i-frames ignore a shot, a white shot is cut by a slash.
- Accept: playable in the web build at ≥30 fps on a laptop; check.sh passes.

### P2 Camera modes — DONE 4 Dec 02:50 (G2): `CameraZone` + Player view_cam blend; `camera_test.tscn` 21 checks
- [x] K1 Camera zones (Area3D) switch smoothly between: third-person orbit, fixed side-scroll (movement locked to a 2D
  lane), top-down (fixed high angle, 8-way movement relative to screen). Blend ~0.6 s, no pops.
- [x] K2 Movement input is remapped per mode (side-scroll: left/right + jump only).
- [x] K3 Lock-on still works or is disabled cleanly in fixed modes.
- [x] K4 Test scene with all three zones in a row; a headless test switches zones and asserts camera mode.
- (Reuse option: Phantom Camera addon, MIT, github.com/ramokz/phantom-camera, if hand-rolled zones get messy.)

### P3 Vertical slice (docs/STORY.md "Vertical slice") — part 1 DONE 4 Dec 04:45 (G3): S1 hub, S2 waystone lighting, S5 title + save/load; `slice_test.tscn` 21 checks; part 2 DONE 4 Dec 06:30 (G4): S3 Belfry, S4 Choir Moth + chapter end; `belfry_test.tscn` 28 checks
- [x] S1 Thistlecombe hub: greybox village, 3 NPCs with dialogue (Mirela, Oona, children), dialogue box UI, quest log.
- [x] S2 (greybox; lane hedges + chalk deer still to dress) Saltgrass Downs field: open area, sunken-lane side-scroll segment, waystone lighting (colour-restore effect).
- [x] S3 Drowned Belfry dungeon: top-down rooms, brazier puzzle, lore satchel pickup. (G4; chalk herons still to add)
- [x] S4 Boss: Choir Moth, 3 phases as in STORY.md; ends the chapter with the hook scene + text card. (G4; hook = text card)
- [x] S5 Save/load (user:// JSON), pause menu, title screen with "New game / Continue / Options".
- [x] S6 Basic HUD: health, ember cooldown, lock-on marker, area name card. (show1: controls card rewritten, debug line behind `qa=debug`, one area card at a time)
- Early parts already built in session 0b: dialogue box `game/scripts/ui/dialogue_box.gd` (`DialogueBox.say(tree,
  [[speaker, line], ...])`, typewriter, auto-advance, F/jump skips), story beats `game/scripts/story/prologue.gd`
  (greybox Mirela at the test waystone), intro text card, HUD hp/ember/lock/wave (S6 partly).
- Accept: a new player can finish the slice in 30–40 min in the web build; nothing blocks progress.

### P4 Systems (only if the slice is fun)
- Weapon upgrades, our own stat-mod system ("inks" written into the wickblade), a side activity (marsh fishing or
  chalk-garden), Route B start (play as Nell in the inverted Saltgrass Downs), endings scaffolding.

### P5 Assets and audio
- Low-poly CC0 models (Kenney/Quaternius) or our own; own shaders for the Pale (desaturate + paper-white edge).
- **Art loop (4 Dec, Parvez "go AAA")**: 10 developer/evaluator iterations, plan in `/work/pale-atlas-ops/loop/PLAN.md`,
  art bible `docs/ART.md`, pipeline `tools/assets/README.md`.
  - [x] A1 Pipeline + Teo (iteration 1, run art01): CC0 Quaternius base body + animation libraries fetched and
        credited; `tools/assets/` builders (clothes as skinned shells, world-space retarget); `Humanoid` actor;
        Teo is a rigged, dressed model whose animation follows the Player state (`tests/anim_test.tscn`, 34 checks);
        wickblade slung on his back and drawn on attack, courier lantern on his belt; clothes carry own tiling
        weave/leather detail maps; textures VRAM-compressed; glow on emissives.
  - [x] A2 Combat animation pass (iteration 2, run art02): each swing clip starts late enough that its measured
        blade contact (peak tip speed) lands 35 % into the LIGHT/HEAVY active window (windows untouched, speeds
        ≤ 1.3×, re-measured by `tests/anim_test.tscn`); swing recovery clips; Jump_Start / Jump_Land; dodge = the
        dive of `Roll` at 2× + a short tail; cast clip when standing, `Hit_Head` on hard knocks; dodge and perfect
        evade leave afterimages of the real mesh (pooled ghosts, rim shader); blade trail ribbon; scabbard on the
        back (tip above the knees), shorter blade; arms pulled in (`ADDUCT` in `build_anims.py`); Teo's younger
        proportions (bone scales) and a real scarf with a verlet tail. Open: turn-in-place, directional hit
        reactions, cast while running (needs layered animation), younger face texture (A3).
  - [x] A3 People (iteration 3, run art03): Mirela, Oona, Pip and Wren are rigged, dressed humans on the shared
        rig (female base body, tube skirts, own recipes); `Npc` actor (idle clip, body turns to Teo in dialogue,
        head look inside 7 m, talk clip on their own lines, props on bones); no capsule left in the hub or at the
        waystone (`tests/npc_test.tscn`); Teo's face younger (stubble painted out, narrower jaw, lighter brows);
        a lone light attack hands control back sooner; scarf tucks in during the roll. Open: sitting villagers,
        blink, children's limb proportions, triangle counts above the 15k target (16.8k–18.9k).
  - [ ] A4–A6 Scenery: field, hub, Belfry with PBR materials and set dressing. [ ] A7 lighting/atmosphere/post.
  - [x] A8 Enemies as models (iteration 4, run art04; done before the scenery on Parvez's order of work):
        Chalk Hare, Smudge and Choir Moth are our own code-built models (`PaleMesh`) in a drawn style (chalk
        white, boiling ink outline, pencil hatching: `pale_chalk` / `pale_hull` / `pale_wing` shaders), posed
        from the AI state; pink telegraph, white hit flash and a burn-away death on every one; the Moth's eight
        wing eye-spots close as its health drops; hitboxes and AI unchanged (`tests/enemy_test.tscn`).
        Also: dialogue two-shot camera (`Player.set_talk_focus`), name tags that fade near Teo and in dialogue
        (`NameTag`). Open: the Moth's ground telegraphs and glyph shots are still the old flat shapes (A9);
        enemies have no sound of their own.
  - [x] A4 World A, Thistlecombe hub + light (iteration 5, run art05; owner re-priority, William msg 36600):
        no greybox block left in the hub. Timber houses with lit windows round the well, market stalls, cart,
        barrels, crates, hay, bench, lantern posts, washing lines, shop sign, fences down the west road, dry-stone
        boundary walls: CC0 kit models re-surfaced with Poly Haven PBR sets through `WorldKit` + `world_surface`
        shader. Ground = cobbles / dirt paths / grass blended by a painted mask, 11k swaying grass tufts and
        wildflowers (MultiMesh), trees and bushes with leaf-card crowns, rolling downs beyond the walls. Poly Haven
        overcast sky, low warm sun with soft shadows, haze, glow, filmic grade. Everything drains to white on
        the west road (the Pale). Same play footprint as the greybox (`tests/world_test.tscn`).
        Also (eval 04 MUSTs): the dialogue camera keeps the speaker in frame (spot test: clearance, line of
        sight, framing; pull-back when Teo moves) and the lock-on camera keeps the target on screen in narrow
        spaces (pitch follows the target, over-the-shoulder when squeezed); both under test.
        Second pass: inn, blacksmith and stable on the green, a windmill with turning sails on the north down,
        cloth washing that sways; the boss intro locks the camera onto the Choir Moth by itself. On the Downs the
        white road wedges became worn cart tracks with wooden finger posts.
  - [x] Music A: sound (iteration 6, run art06): all six cues re-rendered from real instruments and voices
        (`music/src/palesampler.py`; VSCO 2 CE + a choir / men's crowd / soprano bank built from three CC0
        Freesound recordings); every full stem has strings, horns, trombones, tuba and timpani and the choir on the
        theme; voice stems: solo voice (title, end) and choir; boss keeps the choir stabs. Music ships as its own
        `music.pck`, fetched after start (`Music.pack_state`), so the first load no longer carries it. The HUD
        controls hint sits on a dark plate.
  - [x] Music B: writing + songs (iteration 7, run art07): leitmotif web (the Kindling head quoted in the hub and
        Downs cues; a four-note "Pale" motif in the Belfry cue, the boss cue and the Belfry Lament), a rhythm
        section under the Downs and boss cues, and three one-shot vocal songs for solo voice, choir and orchestra:
        "Lantern Hymn" (waystone kindling; title screen after 60 s idle), "Belfry Lament" (the water drains),
        "Kindled (sung)" (chapter-end card). `Music.play_song()` ducks the area cue under a song. Sung on a vowel:
        invented-language lyrics are NOT done and need a singing-voice model, which the project rules exclude.
        Open: more recorded notes for the solo voice, a second choir take per pitch.
  - [x] World B polish, land + light (iteration 8, run art08): the Downs' ground is covered (24k+ short three-plane
        turf tufts in clumps, long saltgrass in drifts, flat sedge clumps, olive / straw / grey-green drifts of colour
        in plants and terrain: `SaltgrassSet._grass`, terrain `mottle`); outside the Belfry the plants are low clumps
        that read from the top camera (no crossed cards there); round keep-out colliders on the hub well and the
        waystone (Teo no longer stands in them; 16-direction tests); the hub's grade moved to the Downs' (weaker sun,
        lighter and softer shadows, greyer haze, greens pulled back); the boss card prints on the top edge, off the
        moth. Music: direction changed by Parvez (msg 36954, "similar to nier music ... use proper tools"):
        `sfizz_render` + SFZ maps of VSCO 2 CE and VCSL (CC0) behind `music/src/sfzrender.py`, research and an
        A/B of the title tune (`ab_title.py`); no game cue changed this round (docs/MUSIC.md, art loop 8).
  - [ ] Music C (iteration 9+): NOT accepted by Parvez (4 Dec 20:09, msg 36982: "song is still bad, the instrument
        quality is subpar"). One test cue (the title) until he says it is good: better recordings (Salamander piano
        in place, CC0 solo cello + guitar next), a performance layer, a recorded hall, a brighter master; the two-note
        voice off exposed lines until a real recorded voice exists. Audiobox = regression alarm only. No other cue is
        re-rendered before that (docs/MUSIC.md, art loop 8).
  - [x] (art09) Boss of Act 1 is no longer a moth: **the Cantor**, a hooded choirmaster on bell ropes, same fight (Parvez 4 Dec 20:35, msg 36992: "can you not make the boss a moth?
        something else"). New original body, name and lines on the same fight; candidates in
        `/work/pale-atlas-ops/loop/iter_08/dev.md` "Boss: not a moth". docs/STORY.md section 4 changes with it.
  - [x] A5 World B (Saltgrass Downs + waystone) and [x] A6 World C (Drowned Belfry): the sets were built by the
        parallel run pwb (commits 6aca2ef, 7f81714: `SaltgrassSet`, `BelfrySet`, water shader, `tests/worldb_test`; it
        left no handoff entry) and polished in iteration 8 (above). [ ] A7 props/markers
        (waypoint wedge). [ ] A9 VFX + UI. [ ] A10 perf + polish + proof.
  - [x] (art10) Bell chamber stonework (piers, broken arch springers, fallen drums), lit horizon band + light puddles at
        the Cantor's wake, Downs long grass as real pointed blades, softer arena scuffs, Cantor readable at fight
        distance (wider stole, bigger eyes, fold lines, closed hem), piers between camera and boss fade.
  - [x] (art11) Title screen = the lit waystone on the Downs half drained to blank map paper (`TitleBackdrop`,
        no boxes, ember focus dot, wall-clock fade-in); long grass v2 (20 fine blades, root→tip ramp, value matched to
        the turf); boss-deck puddles feathered + fresnel (`puddle.gdshader`); stair-head + north chamber walls fade
        (`cam_fade`) when they block the fight camera; native Cantor-at-9-m look view (`cantor_fight`).
  - [x] (art12) Camera fade that is really drawn (`CamFade`: per-node copy of the material on a `CAM_FADE` variant of
        `world_surface.gdshader`, 4x4 Bayer screen-door discard, not in the shadow pass; `GeometryInstance3D.transparency`
        is not drawn by the Compatibility renderer, QA11-01); piers, tower corners, roof posts + beam and stair-head walls
        fade on camera→Cantor (3 heights)/Teo; lock-on camera kept over the deck by `CameraWalls` (layer CAMERA_WALL, on
        the spring arm's mask only during the fight); stair-head walls thin to 0.6 within 2 m of the camera; warm key
        light on Teo in the fight; north parapet closed (QA11-07); broken saves never offered by Continue nor overwritten
        (`.bad`, QA11-03/04, `tests/save_test`). Fade pixel proof: `look.sh <dir> fade` + `tools/fade_proof.py`.
  - [x] (art13) The Cantor fight is paced (QA12-02/QA11-05: it died in 10–16 s): HP 600, damage per hit window capped
        50 / 35 / 45 by phase, hits past the cap or outside a window are refused ("guarded"), 4 s stun immunity after a
        stun ("wary of the light"), phase-2 windows open on each bell ring, phase-3 windows on each dive landing, and the
        intro line holds him (QA12-03). `tests/boss_pace_test` plays the fight with real inputs: honest bot 60–120 s,
        light-only 60–150 s (check.sh honours `## check-frames: N` in a test's .gd). Deck: every cam_fade node thins to
        0.6 within 3 m of the fight camera, TeoKey 1.3; CameraWalls 2 m outside the parapet (QA12-05); nave wall piers
        fade in the TOP view (QA11-11); a save naming the title / a test scene loads the hub (QA12-04).
  - [x] (art14) Web sound: `game/default_bus_layout.tres` (Master; Music, Ambience, SFX −4 dB, all → Master), no script
        adds a bus at runtime (QA12-15/QA13-01: the browser build was silent); web samples kept (QA 13 v3), the bed's
        layer b starts at 0 on the web (a web sample loops [offset, end], QA13-09); `tests/bus_layout_test`; live proof
        `tools/web_audio_check.py <url> <dir>`. Boss camera at the stair head (QA13-02): stair-head side walls on
        `Layers.STAIR_SIDE_LAYER` 8 and hidden during the fight, `ArenaSeal` (Teo's body only) at CHAMBER_Z + 0.6 drawn
        as an ember floor line that flares near him. Teo reads on the deck (QA13-05): key 2.0 + jacket ×2.5 in the fight
        only. Phase 2 opens with a 1.2 s beat (flash + his line, spoken over the fight); honest pace window 60–130 s.
        Smudges stand on the floor (QA12-10); the near-hide covers every Player mesh (QA12-12).
  - [x] (art16) The Cantor's fight is staged (iter_16 P2): a 4.2 s reveal (`StageCam` in player.gd, bowed pose, eyes
        open one by one, name band, boss bar slides in at 3.4 s; F skips after 1.0 s), a high phase-2 frame (7.5 m,
        −38°), the floor's fall (0.35 s at time scale 0.5 + rumble), a death beat (hit stop, slow-mo, toll, unravel +
        48 drifting lines); `tests/stage_test`, demo `stage16`. Teo's fight look = a rim omni on his sky side on render
        layer 20 only (TEO_RIM_*; jacket ×2.5 removed). Pause card hides the bars; area card rides above a dialogue
        box; console game clock lines ("Clock <s> <what>"); `tools/fresh_web.py` = a fresh player on the live build.
  - [x] (art17) Top-down room camera (iter_17 P1): 80° pitch, the frame holds the room (focus x fixed per room, z
        clamped), no TopFill, no floating pews; boss camera guard at the stair head (P2, stage_test e); the death beat
        ends on the sky (P2b); camera-side fill on Teo in the fight (P4); fresh_web.py sturdy (P3); QA16-05 + QA16-07.
  - [x] (art18) A hit you can read (iter_18 P1): spark burst on the near side of the target, numbers beside the
        target on a HUD layer (CombatMarks), lock brackets + enemy mini HP bar (ring gone), hit-stop by weight, bar
        flash + lost chunk, tip-band blade trail (fan gone), lock camera keeps the target beside Teo (P1h); hurt
        lengths (P2a), landing vars + dip (P2b); QA17-03 / QA17-05 (P3). [ ] P2c turn plant, P4b web hit hold.
  - [x] (art20) Thistlecombe by day (iter_20): sun with a direction (−50, 35) 1.9, shadow 1.0, ambient 0.50, sky
        1.05 (`HUB_*` in thistlecombe_set.gd, hub ruler 6 of 6); village tree + bench (shade you can stand in), stands
        3 + 4, goods on every stand, a cloth strip at 3.25 m; five townsfolk at work (Hobb, Sefa on the bench, Ilse
        the washer, Dunn, Garrow the gate watcher; tinted copies of the four models, one bark each, Garrow's line once
        on the first Belfry arrival; `tests/hub_people_test`). Belfry: shaft step light, brace off the doorway, south
        door daylight; minimap solved numerals grey; Continue from the chapter card = the hub (QA19-02).
        [ ] the Cantor ring ink frame (look_cantor) unverified; per-view people budget in the west view (+68 % dc).
  - [x] (art21) End of chapter 1 again + Downs cover (iter_21): no white slab outside the south door (soft pool 0.24),
        stone rubble pieces (and the StairPlug blocks), the Cantor unravels into 72 fine fading lines, step light 7.0,
        string course above the door, drained-nave floor blotches halved (wayout ruler 7 of 7, nave 0.56×); Downs ground
        in the turf's hue, +16000 turf by the paths, knee-high saltgrass (tests/downs_cover_test); talk camera clear of
        the cart at Dunn (QA20-05); kill-marks freed-node read (QA20-03). [ ] downs_measure 4 of 4 (still 2 of 4).
  - [x] (art22) Small fights out in the open (iter_22): four packs of 2–4 Pale wait on the lit Downs (W1, E1 from the
        stone, S1, S2 in the south lane), wake at 12 m (8 m in the lane) or on a hit, stay cleared until a rest at the
        stone, block resting within 20 m (tests/field_packs_test); death beat without HUD text, tapered lines; r19 card
        saves continue at the hub (QA20-06). [ ] cadence 15–60 s on the walk home (the road is ~105 m: see dev.md).
  - [x] (art23) Road fights after the arena (iter_23): the packs stand once the arena's third wave is down (the arena
        stops at wave 3), W1 (−20, 0) / S1 (−9, 18) in A's clearings, the road home on x = 0 wakes S1 at z 10.3 and S2 at
        z 34.2; minimap ink rings for waiting packs; chalk `lift` on waiting Pale; hub shade sail at START + hub haze
        (fog 0.012 / sky 0.40); chapter card veil before its text; demo takes packs / packs2. (art23a) Downs sun = hub's,
        clearings + lanes, bank grass, combat layer HOLD 8 s on the beat. [ ] rendered acceptance (queue: see iter_23/dev.md),
        P3.2 doorway plug, P3.3 ink death lines, P3.4 field cam fade.
  - [x] (art24) Round 23 live + the deploy gate repeatable (frame clock); packs stand at once on a load and after the
        Belfry (`belfry_reached`), far LOD 18 m (waystone view 287 calls), look_packs ruler (W1 4/4, E1 3/4); Teo
        lifts the blade over his head before the third light cut (BladeRaise) and plants his foot on a > 120° turn;
        arena wave saved (resume at wave 3); Belfry doorway dark stone, death lines in ink. (art24a) Downs air
        0.0095 / 0.40, townsfolk own idles + Garrow's hat + coats, music fade-out 4 s equal-power. [ ] sentinel /
        lift 1.6 render, P3 web arena frames, P2.5 field cam fade.
  - [x] (art25) Something to carry out: the Cantor's baton on the shaft lane after the death beat (glint, one F, flag
        `cantor_baton`, "obtained" line above the minimap, card third line, reload at the saved x; ruler wait 4/4, got
        3/3); raise strip (tip above the head f1–f7); demo tell lines + tells.json, Master limiter −1 dB; clip floor after
        a plant (QA24-01); field_packs_test on the shipped pose (QA24-03). (art25a) Downs air 0.0065 / 0.45, look_people
        clear-line test, Mirela's baton line. [ ] doorway box ≥ 0.80, shaft bottom, raise clip, band vs minimap, QA22-04.
  - [x] (art26) Stone salt: a cleared Downs pack leaves one glinting drop where it fell, walked over (max 3), eaten on
        R / D-pad up (+35 hp over 1 s, no lock), pips under the hp bar, Obtained plate α 0.9; the baton's prompt under
        strip lines, its spot within 5 m on the door side, a nave spot when you walk on; the shaft has a dark still
        bottom; area band and minimap never share the corner; Master limiter after the gain (pre-gain −6 / ceiling −1),
        field take with sound, tells.json in real takes. [ ] turn pose (P3.4), tells ≥ +6 dB 4 of 6.
  - [x] (art27) A sword hit that lands: feel rig (tests/feel_rig: every attack x enemy, chains, a kill, enemy moves
        vs a sideways roll; iter_27/rig.txt); the feel numbers are static vars + Fx.apply_feel(take); five takes on one
        sheet, pick T4 = hit-stop 30/50/65 ms (+20 kill), knock x1.5, flinch 0.30 s / 0.50 rad, sparks 18/60 s that fall
        0.5 m, x1.5 streaks, light shake 0.10 (take_rules 4/4); a mashed R no longer wastes a second salt (QA26-01).
        [ ] damage at the blade's nearest frame (rig sync_f −4..−6 on finisher/heavy), Smudge ring/spiral + Cantor
        ring/spiral in rig part B, the Cantor's flinch lean (0°).
  - [x] (art12a) Title at dusk (`TitleBackdrop`: dusk sun/sky/haze, flame core in glass + glow, embers, muted Downs
        grass, far hills, tree clear of the lantern, heavier wordmark; credits in a rolling box, hover focuses: QA11-08/09).
  - [x] (art12b) First AI ambience: Downs + hub beds, bell + shimmer stingers (Stable Audio Open Small, CPU; autoload
        `Ambience`, `tests/ambience_test`; credit "Powered by Stability AI" in CREDITS.md + in-game). [ ] Belfry bed.
- Music track (see docs/MUSIC.md): original, composed in code and, since art loop 6 ("Music A"), played by our own
  sampler from real CC0 recordings (VSCO 2 CE orchestra, a recorded choir, a solo voice; no GM soundfont). Adaptive layers per area (quiet / full / vocal-like). Cues: title, Thistlecombe,
  Saltgrass Downs, Drowned Belfry, Choir Moth boss, chapter end.
- Accept: every track original, licence of each sound source in CREDITS.md; OGG ≤ ~2 MB per track for the web build
  (songs ≤ ~3 MB each; all music is in music.pck, outside the first load).
- [x] M1 tooling (mido + FluidSynth + FluidR3_GM, MIT) and cues title / hub / field with quiet/full/voice stems
      (≤ ~1.4 MB per stem; 3 stems per cue). [x] M2 dungeon / boss / end + mix pass (EQ in palelib, music/src/qa.py). [x] M3 music_director.gd (autoload Music, bar-synced crossfades, scene/combat/boss hooks, music_test).

## Out of scope (until someone asks)
Ripped or "inspired-by" copies of real NieR assets/music, voice-actor cloning, paid generation, multiplayer.
