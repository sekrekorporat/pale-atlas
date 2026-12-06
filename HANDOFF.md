# PALE ATLAS — handoff (newest session on top)

## Session art27 — ART loop iteration 27 (MAIN BUILDER, Opus, 6 Dec 21:50–22:55; side 27a)
**Live: 81c0339** (gh-pages dbe287c, version.txt 22:45; check.sh green on 397cddf, 41 tests; first load 38.41 MB).
Brief: `/work/pale-atlas-ops/loop/iter_27/spec.md` (LEAD 26, PLATEAU focus "a sword hit that lands"). Report:
`iter_27/dev.md` (numbers, what I see, Calls I made). Rig numbers: `iter_27/rig.txt`.
- **Feel numbers are tunable**: `Player.hit_stop_table` / `knock_scale` / `hit_shake`, `Enemy.flinch_lean` /
  `flinch_time`, `Fx.spark_life` / `spark_fade_from` / `spark_fall` (spark shader `fall` uniform) / `spark_count` /
  `disc_life` are static vars. `Fx.feel_table(take)` / `Fx.apply_feel(take)`: T0 = round 26 (`Fx.FEEL_T0`), T1 short
  stop, T2 the enemy goes, T3 sparks stay, T4 = all three (+ light shake 0.10), T5 = T4 + `PA_FEEL_T5` JSON (dev).
  **The defaults are T4 since art27** (marks_test / hare_hit_test follow them).
- **tests/feel_rig** (check.sh test, ~25 s): part A = light1/light2/finisher/heavy/ember x hare/Smudge/Cantor through
  `Player.press()` (`RIG hit` contact/blade/sync frames, dmg, events, stop, push, lean, react, recover), chains,
  a kill; part B = hare lunge, Smudge fan, Cantor fan + dive vs a sideways roll k = 18..0 (`RIG dodge/window`).
  `PA_FEEL_TAKE=T4` measures a take. Prints `RIG FINDING` lines (reported, not asserted, in round 27).
- `Enemy.ai_hold` (dev/test): AI held, hit reaction live (hare: WANDER stays, else CHASE; RECOVER still runs).
- `dev/look_hit.gd` `LOOK_HIT=takes LOOK_TAKES=T0,T1,..`: one combo (3 lights + heavy) on a 74-hp hare per take,
  every frame saved + `LOOKTAKE` lines for `iter_27/visual/take_rules.py`.
- Salt guard (QA26-01): `eat_salt()` counts the heal still in flight.
- Open: damage lands at the start of the active window (rig sync_f −4..−6 finisher/heavy after T4); the Cantor's
  body does not lean on a hit; part B lacks the Smudge ring/spiral and the Cantor ring/spiral.

## Session art26 — ART loop iteration 26 (MAIN BUILDER, Opus, 6 Dec 16:43–~18:20; side 26a, no side b)
Brief: `/work/pale-atlas-ops/loop/iter_26/spec.md` (LEAD 25). Report: `iter_26/dev.md` (numbers, "Calls I made",
what is still landing). Theme "the baton you cannot miss + something the Downs give back (stone salt) + the master".
- **Stone salt** (new `scripts/world/pickup.gd`, class Pickup): the 4-point glint + ink hull + contact shadow lifted
  from belfry.gd (`Pickup.add_glint`, `INK_SHADER`, `SHADOW_SHADER`; the baton uses them). A cleared Downs pack
  (`field_packs.gd _drop_salt`, called from `_on_member_defeated`) leaves ONE drop where its last member fell (clamped
  1 m inside `SaltgrassSet.FIELD`, on `height()`): 3 chalk-cream crystals, glint 0.9 m up, shown 0.5 s after the kill.
  Walk within 1.1 m (not while the arena fights): `Save.set_salt(+1)` (max 3; at 3 it stays, no line),
  `hud.obtained("stone salt")`, Sfx area x1.5 −6 dB, rise 0.3 m + fade 0.25 s; first take: flag `salt_seen` + toast
  "Stone salt. R to eat it." (pad: D-pad up). `reset_cleared()` (waystone rest) frees untaken drops; a scene change does.
- **Heal** (input `heal` = R / D-pad up, `player.gd eat_salt()`): salt −1, +35 hp over 1.0 s (`heal_left`, no input
  lock, a hit does not stop it), Sfx flare x1.6 −8 dB, a 0.4 s chalk-cream rim (`RIM_SHADER` as `material_overlay`
  on Teo's meshes). Full hp / no salt: nothing, `hud.salt_refused()` shakes the pips.
- **HUD** (hud.gd): `SaltPips` = 3 diamonds 8 px at y 44–52 under the hp bar's left end (hidden until `salt_seen` and
  with the bars); `HpChunk.bite()/grew()` = the regained part in cream 0.3 s; Obtained plate ink α 0.9 (was 0.8).
  `Save.salt()/set_salt()` (`data["salt"]` 0–3, old saves 0). tests/salt_test (new) + lines in field_packs_test, save_test.
- **Baton after QA 25** (belfry.gd): the prompt shows whenever `nearest_use()` has something, strip line or not (hidden
  only for a BOX line / a choice: `_box_blocks_use()`); `baton_spot()` keeps the rod within 5 m of Teo on his door
  side first; walking on into the cut moves it to the nave (`baton_nave_pos()` = NAVE_SPOT 2 m toward the south door,
  y 0), reloads without the flag spawn it there. Take chime = Sfx area x1.26 −4 dB. baton_test + 4 runs.
- **Shaft bottom** (belfry.gd `_build_shaft`): the deep plane is dark still water (`SHAFT_STILL` (0.10, 0.115, 0.13),
  matte), no sky mirror under the lane.
- **Area band vs minimap** (area_card.gd + wayfinder.gd): a delayed card is in group `area_card_pending` from `show()`
  on; the minimap waits for it and comes back 0.4 s after the band (`CARD_AFTER`), one fade-in. tests/band_test (new).
- **Master** (default_bus_layout.tres): Master 0 dB, HardLimiter pre-gain −6 / ceiling −1 / release 0.1 (effects run
  before the fader). demo_driver: tells.json path from `Engine.get_write_movie_path()`, `clip_fps=` arg, `Teo hit <hp>`.
- **Look scripts**: dev/look_hit.gd stands Teo on the fighting ground and quits 3 on a spot outside FIELD−2 m
  (`LOOKHIT spot ok/BAD`); dev/look_salt.gd (salt_wait / salt_got, `LOOKSALT item x y`).
- Open: P3.4 turn pose (cut; untested diff in `iter_26/main_work/p34_turn_pose_untested.diff`: the spec's 14 rad/s
  cannot meet its own 0.20–0.30 s window after a 0.16 s plant), tells ≥ +6 dB 2 of 6 (MEVAL 26's call), the leg-IK
  braking pose, pips at 640×360 and the band at 640×360 not run (headless 1280 only).

## Session art25 — ART loop iteration 25 (MAIN BUILDER, Opus, 6 Dec 11:47–~13:25; side 25a, no side b)
Brief: `/work/pale-atlas-ops/loop/iter_25/spec.md` (LEAD 24). Report: `iter_25/dev.md` ("Calls I made", numbers,
what is still landing). Theme "something to carry out of the Belfry + the strips that prove Teo's raise".
- **Cantor's baton** (story/belfry.gd): at `_end_beat` + `BATON_AFTER` 0.6 s a code-built rod (`_baton_rod_parts`: wood +
  bone cap, ink hull `BATON_INK_SHADER`, contact shadow) + a 4-point cream glint (`GLINT_SHADER`, billboard, gain 3.0,
  pulse 1.6 s) + an OmniLight lies on the shaft lane at `baton_spot()` (nearest flat in `BATON_FLATS` ≥ 2 m from Teo and
  his drop; saved as `baton_x`, default 2.0). One F (`nearest_use()` "baton"; `_input` takes it even while a strip line
  plays) → flag `cantor_baton`, `hud.obtained("the Cantor's baton")`, Teo's line, rise/turn/fade gone at 1.45 s,
  input locked 0.25 s. Card third line "Carried out: the Cantor's baton." with the flag; the +12 s hint skips Teo on
  the east step (`on_east_step()`). A load without the flag puts the rod back at the saved x. tests/baton_test (new).
- **HUD** (hud.gd): `obtained(text)` = small plate right-aligned with the minimap, 158 px above the bottom, max 2 rows,
  hidden with the minimap (dialogue box / map / menu / boss intro); `obtained_rects()` for tests (hud_test P0.3).
- **Sound proof** (qa/demo_driver.gd): `tell <enemy> f<N> <t>` lines + `<take>.tells.json` next to `--write-movie`
  (tell_frame at 30 fps); `packs2` runs 13 s past the last kill. Master bus AudioEffectHardLimiter ceiling −1.0
  (`default_bus_layout.tres`, bus_layout_test).
- **Teo** (player.gd): `PLANT_CLIP_FLOOR` 0.2 / `PLANT_CLIP_GAP` 0.1 = after a plant the clip stays ≥ Walk with the
  stick held, at most one switch per 0.1 s (turn_test f1/f2). field_packs_test measures the shipped pose (h2 = sentinel).
- **Look scripts**: dev/look_hit.gd `LOOK_HIT=raise,turn,clip` (strips: `LOOKRAISE`/`LOOKTURN` lines); dev/look_wayout.gd
  rw_wait / rw_got (`LOOKREWARD item x y`) and `LOOK_WAYOUT=card` (card frame only, 3D off). Ruler
  `iter_25/visual/reward_seen.py wait|got`.
- Open: doorway box luma 0.734 (< 0.80, the box takes the recess), P0.6 shaft bottom, P1.2 raise clip, P3.2 band vs
  minimap, P3.4 QA22-04 fade; turn strip / wo_card / field take land in iter_25/shots + clips if the queue allowed.

## Session art24 — ART loop iteration 24 (MAIN BUILDER, Opus, 6 Dec 08:28–~10:10; side 24a, no side b)
Brief: `/work/pale-atlas-ops/loop/iter_24/spec.md` (LEAD 23). Report: `iter_24/dev.md` ("Calls I made", numbers,
what is still landing). Theme "round 23 live + packs you can see + Teo's raise and plant + the way out".
- **Deploy gate** (player.gd, effects `Fx.game_ms()`): the hurt-stop gate counts physics frames on the frame clock
  (headless / `Fx.frame_clock`), wall time in play; boss_pace_test is repeatable under load (46 / 38 / 39).
- **Packs**: field_packs.gd `_lit_seen` decided before `_ready`'s await (stand at once on a load); `arena_done()` =
  lit and (downs_cleared or `belfry_reached`); `SENTINEL` option (off; ChalkHare `sentinel` sit-up pose). enemy.gd
  far LOD: `far_lod_m` 18 (one merged "FarLOD" mesh per dormant Pale past it, idle pose frozen; off on wake);
  a dormant Pale at dissolve ≥ 0.999 hides its body. dev/look_packs.gd: `PA_LOOK_VARIANTS` (sub-folders), waits for
  dissolve 0, perf frames (lodoff / lod30 / nopacks / nohud), forced-minimap frame, `LOOKPACKS box|perf|state|rings`.
- **Teo** (player.gd): LIGHT[2] wind-up 0.20 / recover 0.30 (clip from 0.331 s) + `BladeRaise` SkeletonModifier3D
  (right arm up to 46° about the shoulder, w from `raise_weight()`); turn plant (`PLANT_*`: > 120° at > 4 m/s,
  0.12 s hold, brake to 0.4 × run, lean back, push-off, turn rate 24 for 0.25 s; dodge / attack cancel; off when
  locked on). tests: anim_test (in-play raise block), NEW turn_test.
- **Save**: `belfry_reached` (belfry.gd on arrival), `arena_wave` (prologue.gd `_on_wave_cleared`; `Arena.resume_at`).
- **Belfry** (belfry.gd): GLOW_SHADER `base` colour (door DOOR_DARK before its light), BEAT_INK jambs, death-beat
  lines tween to ink as they rise (BEAT_INK_AT 0.45 s, 0.35 s). wayout_test checks both.

## Session art23 — ART loop iteration 23 (MAIN BUILDER, Opus, 6 Dec 06:29–~08:05; side 23a, no side b)
Brief: `/work/pale-atlas-ops/loop/iter_23/spec.md` (LEAD 22) + ADDENDA 1–2. Report: `iter_23/dev.md` ("Calls I made",
numbers, what is still landing from the heavy queue). Theme "the road home after the arena + a washed hub with shade".
- **Road packs** (world/field_packs.gd): W1 (−20, 0), S1 (−9, 18) (A's clearings); `arena_done()` (saltgrass_lit +
  downs_cleared) gates the draw-in; no proximity wake while an arena Pale lives (`_arena_fighting()`), a hit still wakes;
  `waiting_centres()`; `_ready` waits a frame. arena.gd `last_wave` 3 (0 = endless). prologue.gd: a load with
  downs_cleared = arena autostart off, waves 1/3 done; `LIT_SAT` 0.85. tests: field_packs_test (road run x = 0),
  minimap_dots_test `_packs()`.
- **Minimap** (ui/minimap.gd): hollow INK ring per waiting pack (`PACK_R` 4, `PACK_STROKE` 1.5, `PACK_INSET` 6), `pack_marks()`.
- **Chalk lift** (pale_chalk.gdshader `lift`, enemy.gd `DORMANT_LIFT` 1.0, `dormant_lift()`, env `PA_CHALK_LIFT`): paper
  only, ink unchanged; 1.0 on wake.
- **Hub** (world/thistlecombe_set.gd): `HUB_FOG` 0.012, `HUB_FOG_SKY` 0.40, `HUB_SAT` 0.74; `_shade_sail()` (SAIL_A/B,
  SAIL_TOP, SAIL_W, SAIL_DYE; WorldKit.CLOTH, 12×6 grid, pole colliders "SailPoleBody", meta no_batch). Dev env
  `PA_HUB_SAIL` ("ax,az,bx,bz,h,w" / "off"), `PA_HUB_AIR` ("fog,sky,sat"); dev/look_world.gd `LOOK_VARIANTS`
  ("name:light[:sail[:air]]", "-" = shipped) + `LOOK_ONLY`. The sail spot may be changed after this session by
  `iter_23/main_work/p2_apply.sh` (render-picked; commit says so).
- **Chapter card** (story/belfry.gd `chapter_end()`): veil 1.6 s first, then the text Control 0.6 s.
- **Demo** (qa/demo_driver.gd): `packs` (z −4 → S1 → on to z 23), `packs2` (z 24, S1 counted down → S2); music
  layer / cue / duck notes. tools/record_clip.sh `CLIP_RES` / `CLIP_FPS` / `CLIP_QUIT`.

## Session art22 — ART loop iteration 22 (MAIN BUILDER, Opus, 6 Dec 02:22–~04:00; side 22a, no side b)
Brief: `/work/pale-atlas-ops/loop/iter_22/spec.md` (LEAD 21) + ADDENDUM 1. Report: `iter_22/dev.md` ("Calls I made",
numbers). Theme "small fights out in the open + the chapter end, clean".
- **Field packs** (NEW world/field_packs.gd, `FieldPacks`, added by prologue.gd `_ready` after `SaltgrassSet.build`):
  `PACKS` W1 (−25, 2), E1 (20, −16; 2 hares + 1 smudge), S1 (−16, 20), S2 (0, 42, the south lane); members laid out by
  `layout()` (seeded, ≤ `SPREAD` 2.2 m, `spot_ok()` = the spec's constraints). Before `saltgrass_lit` no packs; at the
  kindle each is drawn in (dissolve backwards) as the colour ring reaches it. Waiting Pale are `Enemy.dormant` (group
  `pale_waiting`, not `enemies`: music, HUD fight lock, lock-on, minimap and the rest prompt ignore them; `_idle()` bob);
  `wake()` at `WAKE_R` 12 m (`WAKE_R_LANE` 8 m) or on a hit, with `Fx.puff`; none in the first `ARRIVAL_CALM` 4 s.
  Cleared = Save flag `pack_<id>` until `rest()` (`reset_cleared()`); `can_rest()` false with a living Pale within
  `REST_ENEMY_R` 20 m (arena Pale anywhere). Mirela's wave-3 line points at them. `tests/field_packs_test`;
  `dev/look_packs.gd` (`look.sh packs`: pk_w1_wait, pk_e1_wait, pk_s1_wake, perf); demo `packs` (record_clip.sh packs "" qa=field).
- **Death beat** (story/belfry.gd): `hud.set_beat_quiet()` clears the tutorial prompt / holds toasts / hides the boss bar
  (`BossBar.suppressed`) from `_death_beat()` to `_end_beat()` (QA21-04); the 72 lines are tapered strokes
  (`beat_stroke_mesh()`: full width for 2/3, to a point over `BEAT_TAPER` 1/3). `TopRoom.FLOOR_DRY_K` 0.5 → 0.2.
- **Save** (save_game.gd `_load_valid`): a round-19 card save (Belfry + `chapter1_done`, no `garrow_hello`) loads at
  the hub with `arrive_from` belfry (QA20-06). demo_driver `_moth()` null-safe; demo notes print the drawn-frame count.

## Session art21 — ART loop iteration 21 (MAIN BUILDER, Opus, 5 Dec 22:43–6 Dec ~02:40; side 21a, no side b)
Brief: `/work/pale-atlas-ops/loop/iter_21/spec.md` (LEAD 20) + ADDENDA 1–2. Report: `iter_21/dev.md` ("Calls I made",
measured numbers, budget). Theme "the end of chapter 1 again + grass that covers the Downs".
- **Way out of the Belfry** (story/belfry.gd): `OutsideDay` is no slab any more: its own shader (`OUT_SHADER`) fades it
  from 1 (seen from the nave) to `OUT_POOL_ALPHA` 0.24 over `OUT_FADE_Z` once Teo / the camera pass the door; rubble =
  `BelfrySet.rubble_piece()` (tilted, uneven, capped, sunk; own rng seed 2121) in stone `RUBBLE_MOSS` 0.12 (also the
  StairPlug's three fallen blocks); death beat `_beat_line()` = 72 fine lines 0.012 m that drift up 8–14 m and fade;
  `STEP_LIGHT_ENERGY` 7.0; shaft string course 1.55 m higher. `TopRoom.FLOOR_DRY_K` 0.5 halves the floor's macro / moss
  as the nave drains (world/top_room.gd).
- **Downs cover** (world/saltgrass_set.gd): `GROUND_TINT` (turf hue at the ground's value), terrain uniform
  `blade_detail` (`BLADE_DETAIL` 0.2; 0 = hub default), turf `TURF_BASE` 24000 everywhere + up to `TURF_MAX` 40000
  within `TURF_NEAR` 18 m of the paths, partners 0.7 / ±0.25 m, long saltgrass `LONG_H` 0.45–0.75 m from patch 0.3.
  `SaltgrassSet.cover_layout()` = every cover instance as data (tests read it: headless MultiMeshes have no buffers);
  `tests/downs_cover_test`. downs_measure still 2 of 4 on the four ruler frames: see dev.md (the near ground holds
  15–18 tufts per m², but the low turf clumps barely differ in luma from the turf-hued ground; the lever is the
  ground's VALUE, not more tufts; tried and NOT shipped (`iter_21/main_work/r3_var.sh`): `GROUND_TINT` × 0.75 and × 0.65 +
  `BLADE_DETAIL` 0.25 move the frame's ground luma only 2–9 % (the tint sits under the light, ambient and haze) and stay
  2 of 4; lighter near blades over the ground are the next lever).
- **Talk camera** (player.gd, QA20-05): `_talk_room()` sweeps the SpringArm's own sphere (`cast_motion`); when both
  usual sides are blocked, swings × 0.6 / 1.2 / 1.35 / 0.3 at `TALK_ARM_ALT` 3.3 m within `TALK_ALT_FRAME` 0.34 rad.
  `tests/qa20_hub_walk_test` (QA's, with arm-hit ≥ 2.5 m and off-axis ≤ 0.35 rad checks) + `tests/qa20_kill_marks_test`.
- **combat_marks.gd** freed-node read untyped (QA20-03). Dev: `dev/look_wayout.gd` frames `wo_nave_k1`, `wo_out` (after
  the TOP camera's blend, card hidden); `dev/look_field.gd` prints `LOOKFIELD perf <view> draw_calls primitives`;
  `dev/tri_count.tscn` headless triangle sum. Deploy + web numbers: `iter_21/shots/numbers_main21.txt`.

## Session art20 — ART loop iteration 20 (MAIN BUILDER, Opus, 5 Dec 19:51–~21:45; side 20a, no side b)
Brief: `/work/pale-atlas-ops/loop/iter_20/spec.md` (LEAD 19). Report: `iter_20/dev.md` ("Calls I made", budget).
Theme "Thistlecombe by day".
- **Hub light** (thistlecombe_set.gd): `HUB_SUN_ROT` (−50, 35), `HUB_SUN_ENERGY` 1.9, `HUB_AMBIENT` 0.50,
  `HUB_SKY_ENERGY` 1.05, sun colour (1.0, 0.935, 0.84), shadow opacity 1.0, ONE orthogonal shadow map to 44 m.
  Dev only: env `PA_HUB_LIGHT="pitch,yaw,energy,ambient,sky"`; `dev/look_world.gd` renders several settings in one
  run with `LOOK_VARIANTS="A:p,y,e,a,s;B:..."` (frames in `<out>/<name>/`). Ruler: `iter_20/visual/hub_measure.py`.
- **Townsfolk** (`Thistlecombe.FOLK`, story/thistlecombe.gd): Hobb (stand 1 keeper), Sefa (sits on the tree bench,
  `"turn": false`), Ilse (washer: `Interact` replayed, `"repeat"`), Dunn (stand 3 keeper), Garrow (gate watcher;
  `GATE_LINE` once on the first Belfry arrival, flag `garrow_hello`). Group "townsfolk" (NOT "npcs"). `Npc.CAST`
  entries take `"tint": {material name: sRGB albedo}` (cached duplicates, `Npc._tints`). Test: `tests/hub_people_test`.
- **Set**: tree commontree_1 (−6.5, 0, −3.5); bench `TREE_BENCH` (−5.43, 0, −2.21) yaw 200 (body `SitBenchBody`);
  `STANDS` 1–4 with goods; `WorldKit.washing_line(..., top, colors)` (cloth strip at x 12, top 3.25).
- **Belfry**: `STEP_LIGHT_*` spot on the shaft step (fades with the door), `DOOR_DAY_LIGHT_*` at the south door, the
  shaft brace at x 8.8. Minimap: solved numerals `SOLVED` grey. chapter_end: card Continue → hub (QA19-02).
- **Tools**: shot_web.py wayout route = card + hub only, `SHOT_LIMIT` 150 there (env `QA19_SHOT_LIMIT`).
- Deploy + web numbers: `iter_20/shots/numbers_main20.txt` (`iter_20/main_work/deploy20.sh`).

## Session art18 — ART loop iteration 18 (MAIN BUILDER, Opus, 5 Dec 13:43–~15:43; THROUGHPUT v3 with sides 18a/18b)
Brief: `/work/pale-atlas-ops/loop/iter_18/spec.md` (LEAD 17) + addenda 1–3. Report: `iter_18/dev.md` ("Calls I made").
Theme "a hit you can read".
- **Spark** `Fx.spark(parent, pos, dir, kind)` (combat/fx.gd): 8 (light) / 14 (heavy, finisher) cream→amber streaks +
  ink flecks + a 2-frame disc, 0.13 s, on the near side of the target at chest height (player.gd `_apply_hits`); its
  tween ignores the time scale, so it plays through the hit-stop. `Fx.debug_hide` (["spark","number","trail","marks"])
  + `Fx.freeze(tree, on)` + `Fx.show_part()` exist for look scenes.
- **CombatMarks** (`scripts/ui/combat_marks.gd`, made by hud.gd, group "combat_marks"): `Fx.number` lands here;
  numbers beside the target's screen box (14 px right, top level, newest lowest, pitch 1.3 × height, ≤ 5, 0.9 s,
  unscaled time, hidden while paused), four amber corner brackets on the lock target (the old ring is gone), a 4 px
  enemy HP bar 12 px above the brackets (lock target + non-boss enemies hit in the last 3 s).
- **Hit weight**: `Player.hit_stop_ms()` light 55 / finisher 80 / heavy 100 / +35 kill; Teo hurt 70 ms ≤ once per 0.5 s.
  Bars (hud.gd `HpChunk`, boss_bar.gd): white flash 0.12 s, lost chunk hurt-red 0.4 s, drain 0.2 s.
- **Swing mark**: the flat fan (`slash_arc`) is hidden; `BladeTrail` = 0.12 m band at the tip, 0.08 s, ≤ 60°, α 0.55,
  fed only in the active window.
- **Lock camera P1h**: `LOCK_SIDE_M` 0.6 turns the camera so the target stands beside Teo (side picked once per
  target, none for the boss); walking still follows the Teo → target line (`_lock_off` removed in `_input_dir`).
- **Hurt P2a**: HURT lasts its clip (0.333 / 0.433 / Hit_Knockback ≤ 0.8 for |kb| ≥ 9), i-frames max(0.6, len + 0.15).
  **P2b vars** `Player.landed_frame` / `land_speed` + 0.06 m knee dip.
- **P3**: a strip line never hides the minimap (QA17-03, wayfinder + area_card), hud prompt y 560 (QA17-05), no lock
  tip outside ORBIT. **P0**: shot_web `--budget` / `--size` / 110 s per frame; belfry QA drain read as a String.
- Look check: `game/dev/look_hit.tscn` (frames + `lh_boxes.json` for `iter_18/visual/hit_measure.py`); test
  `tests/marks_test`. Deploy + web numbers: `iter_18/shots/numbers_main18.txt` (`iter_18/main_work/deploy18.sh`).

## Session art17 — ART loop iteration 17 (MAIN BUILDER, Opus, 5 Dec 11:10–~13:05; THROUGHPUT v3 with sides 17a/17b)
Brief: `/work/pale-atlas-ops/loop/iter_17/spec.md` (LEAD 16) + addenda 1–4. Report: `iter_17/dev.md` ("Calls I made").
- **Belfry TOP camera (P1)**: pitch 80° (`TOP_HEIGHT` 8.5, `TOP_BACK` 1.5); the frame no longer chases Teo:
  `CameraZone.top_focus()` (exports `top_fix_x / top_x_a / top_x_b / top_x_edge / top_clamp_z / top_z_range`), focus
  x 0 in the nave, 8 in the vestry, z clamped −16.5…−1.35. `TopFill` and the floating pews are gone. The game prints
  `QA belfry: top pitch .. focus (..) teo_px N teo_box WxH` once the blend is done (Teo's box from the posed bones:
  skinned mesh AABBs are the T-pose). Belfry Smudges fire slower volleys (`smudge.gd` exports, ≤ 16 live shots).
- **Boss camera at the stair head (P2)**: `Player.lock_yaw_guard` (Callable) ← `Belfry.passage_yaw_guard()`; stage_test
  case e) dodges at the passage mouth and ray-tests camera → chest through every visible mesh (`vis_block`).
- **Death beat ends on the sky (P2b)**: StageCam tilts to `_beat_at + (0, 14, −6)` after 1.5 s, holds 0.8 s after the
  input returns, blends back over 1.0 s. Native frames: `game/dev/look_beat.tscn`.
- **Teo on the deck (P4)**: `TeoFill` omni (layer 20 only) kept between Teo and the view camera in the fight.
- **QA16-05**: a save between the Cantor's death and the card ends the chapter on load. **QA16-07**: web music pack via
  the browser's `fetch()` (polled in `_process`), HTTPRequest as fallback.
- **Tools**: `tools/fresh_web.py` writes fresh.txt after every row, "NO FRAME (<name>: <why>)" on a timeout / budget.
- Deploy + web numbers: `iter_17/shots/numbers_main17.txt` (`iter_17/main_work/deploy17.sh` chain).

## Session art16 — ART loop iteration 16 (MAIN BUILDER, Opus, 5 Dec 09:13–~11:00; THROUGHPUT v3 with sides 16a/16b)
Brief: `/work/pale-atlas-ops/loop/iter_16/spec.md` (LEAD 15) + its 09:15 addendum. Report: `iter_16/dev.md`.
- **Staged boss fight**: `belfry.gd` reveal (`reveal_running()`, `beat_t`), phase beat, collapse, death beat
  (`_death_beat`, ChoirMoth `staged_death` / `bowed` / `eyes_held` / `show_bar`); camera `player.set_stage_cam()` /
  `clear_stage_cam()` / `set_fight_frame()`. A death in the fight never replays the reveal (RESPAWN_HOLD 1.0 s).
- **Seeded tests and the global RNG**: anything that changes how many `randi()` calls happen before or in the fight
  (blinks held in the reveal, `Sfx.play` variants) changes boss_pace_test's seeded fight. The honest bot now reads the
  dive telegraph and swings from 1.9 m in phase 3 (landed, the Cantor is a 1.2 m sphere at Teo's height).
- **Teo's rim**: OmniLight3D "TeoRim" at `BelfrySet.boss_sky_dir()` × 1.5 + 1 m up, energy 6.0, range 3.2,
  `light_cull_mask` = layer 20 that only Teo's meshes join in the fight (`teo_look_info()`).
- **HUD**: pause card fades bars/prompt/toast (`hud.bars_a`); `AreaCard.lift_for()` keeps the band 4 px above an open
  dialogue box; `DialogueBox.clock()` prints "Clock <physics s> <what>" (lines, toasts, map pages, cards; web: pos).
- **Tools**: `tools/fresh_web.py <url> <dir> [budget]` (fresh player, frames 00_title…08_gate + fresh.txt rows a–f);
  `shot_web.py ?qa=belfry` adds drained.png (`window.paleDrain`); `record_clip.sh stage16`.
- **Music pack on ?qa= starts**: it was always requested; the body was read 1 MB per rendered frame (27+ frames at
  SwiftShader's 0.06 fps); now `download_chunk_size` 16 MB.
- Deploy + web numbers: `iter_16/shots/numbers_main16.txt` (deploy16.sh chain).

## Session art15 — ART loop iteration 15 (MAIN BUILDER, Opus, 5 Dec 07:19–~09:00; THROUGHPUT v3 with sides 15a/15b)
Brief: `/work/pale-atlas-ops/loop/iter_15/spec.md` (LEAD 14). Report: `iter_15/dev.md` ("Numbers", "Calls I made").
- **Belfry TOP view (P2)**: CameraZone TOP 8.5 m up / 6 m back (`belfry.gd` TOP_HEIGHT / TOP_BACK; pitch 55°,
  10.4 m; Teo 54 px tall). EVERY wall that can stand between that camera and Teo is in the nave fade: groups
  `nave_pier` + `cam_fade` (`update_nave_fade` screen-doors it to 0.8 only while it crosses camera → Teo; colliders
  stay). The south wall halves (SouthWallW/E) were added in 71ac560; belfry_test checks them. Nave water:
  `BelfrySet.NAVE_CLARITY` 0.18 (alpha looking down), `NAVE_CHOP` 0.45, `NAVE_SCUM` 0.15; the deep shaft keeps its
  look. TOP-only: `WadeRings` (scripts/fx/wade_rings.gd), `TopVignette`, `TopFill` (shadowless DirectionalLight3D
  from the ESE at −27°, energy `TOP_FILL_ENERGY` 1.1, specular 0.5 for ripple glints). Minimap `PX_PER_M` 4.0 indoors.
  Look numbers come from `game/dev/look_wayfinder.sh <out> belfry` + `loop/iter_15/visual/crop_luma.py`.
- **Area names** = `scripts/ui/area_card.gd` (`AreaCard.show(host, text)`, group "area_card"); no boss name card.
- **Pause card**: "Back to the last rest point" moves Teo only when `hud.gd::_fight_on()` is false (boss bar up, an
  un-held boss alive or a living enemy within 20 m) and never heals (QA14-06); an Options page (VolumeRows) sits on
  the pause card, Esc goes back one level. feel_test frees its hare + Smudge before the pause-menu checks.
- **Arena seal** = `seal_line.gdshader` (core + halo, pulse, flare ×4 on touch). QA14-13: Teo-only parapet walls on
  the bell deck.
- **Sound proof on the web**: `tools/web_audio_check.py <url> <outdir> sfx` (with `?qa=arena`: presses J twice;
  short SFX samples must reach the destination; writes sfx_drive.json).
- **Live**: 8a7476b deployed 08:22 (gh-pages 7c09f3d; check.sh ok; MAIN P1-P5 + SIDE a crowns/title + SIDE b sound
  package). Clip belfry_top.mp4 (Movie Maker, demo belfry) comes from `loop/iter_15/main_work/clip15.sh`.
- Open for round 16: wall face p05 0.181 (want 0.20) and caps +0.064 over the face (want +0.08) in the TOP view —
  the darkest 5 % are mortar lines; try nave ambient or a mortar-free crop. QA13-12 (web stems restart apart).

## Session art14 — ART loop iteration 14 (MAIN BUILDER, Opus, 5 Dec 05:40–07:40; THROUGHPUT v3 with sides 14a/14b)
Brief: `/work/pale-atlas-ops/loop/iter_14/spec.md` (LEAD 13). Report: `iter_14/dev.md` ("Calls I made", "Not done").
- **Web sound (QA12-15/QA13-01 BLOCKER, fixed)**: buses come ONLY from `game/default_bus_layout.tres` (Master; Music,
  Ambience, SFX −4 dB; all send Master). Never call `AudioServer.add_bus()` / `set_bus_send()` at runtime: on the web
  the new bus lands in front of Master and the graph never reaches the speakers. `tests/bus_layout_test` guards it.
  Playback stays `PLAYBACK_TYPE_DEFAULT` (web samples; QA 13 v3 proved they play and follow the fades); switch =
  `Music.PLAYBACK` / `Ambience.BED_PLAYBACK`. A looping web sample loops [play offset, end] (QA13-09): never
  `play(x > 0)` on a looping player in the browser (the bed's layer b starts at 0 there).
- **Proof of sound = `tools/web_audio_check.py <url> <outdir>`** (QA 13's probe: every live AudioBufferSourceNode must
  reach ctx.destination; title > −40 dBFS, hub bed > −60 dBFS at the destination). A clip with sound or "Music: pack
  loaded" in a shot log proves nothing about the browser.
- **Boss camera (QA13-02)**: `Layers.STAIR_SIDE_LAYER` 8 = the stair-head side walls during the fight (hidden, off the
  arm's mask) + `ArenaSeal` (Teo only) at `CHAMBER_Z + 0.6`, shown as the ember `SealLine` that flares near him
  (`belfry.gd::_fight_camera`, `_update_seal`, `seal_info()`). Demo `dodgecam` prints a "DODGECAM SUMMARY".
- **Teo in the fight (QA13-05)**: TeoKey 2.0 + jacket albedo ×2.5 while the fight runs (`_teo_fight_look`). A light
  hung on `cam_yaw` sits 1.6 m up already: local y 1.5–2.2 puts it 3–4 m above the deck, out of range.
- **Phase-2 beat**: `belfry.gd::_phase_beat()` (hold 1.2 s, flash, LINES["phase2"]). Lines spoken during a fight do
  NOT pause the fight; `boss_pace_test`'s bot only stands still while the Cantor holds (`moth.hold`).
- Smudge body shape at y 0.7 (stands on the floor); near-hide re-collects every Player mesh on each hide.
- **Live**: 88ebc76 deployed 06:38 (check.sh ok; P1–P4 + SIDE a HUD + SIDE b dialogue/sound). Demo `hudwalk` (hub,
  Oona's choice list) = clip hud_walk.mp4: `tools/record_clip.sh hudwalk <dir> qa=hub`. Open for round 15: QA13-12
  (web music stems restart apart: `loop = false` + restart all stems in one frame on the web), QA13-07 (side a).
  Lesson: never give `tools/deploy_web.sh` a temp XDG_DATA_HOME (the export templates live under it).

## Session art13 — ART loop iteration 13 (MAIN BUILDER, Opus, 5 Dec 02:09–~04:05; THROUGHPUT v3 with sides 13a/13b)
Brief: `/work/pale-atlas-ops/loop/iter_13/spec.md` (LEAD 12). Report: `iter_13/dev.md` ("Calls I made", "for round 14").
- **Boss pacing** (`enemies/choir_moth.gd`, QA12-02): `MAX_HP` 600, `CAP` = per-window damage [_, 50, 35, 45] by
  phase, `STUN_IMMUNE` 4 s, `RING_WINDOW` 2 s, `DIVE_WINDOW` 1.5 s, `WINDOW_TELL` 0.35. `pacing` (default true) turns
  it all on; tests that push phases by hand set `moth.pacing = false` (see belfry_test). `_open_window(secs)` resets the
  window (stun / ring / dive landing); `_on_damaged` refunds damage past the cap or below the next phase floor and
  counts `guarded`; counters `stuns`, `rings`, `dives_landed`, `guarded`, `phase_t[]` for tests. A phase-3 dive ends
  where it lands (contact damage only during the swoop) and he stays down for the window. Boss damage: glyph 7,
  ring 8, contact 12; phase-3 dive cooldown 3 s.
- **Intro hold** (`story/belfry.gd::start_boss`, QA12-03): `moth.hold` until the dialogue box finishes, or 7 s.
- **`tests/boss_pace_test`**: two whole fights with real `player.press()` inputs (honest + light-only bots); prints
  `BOSSPACE …` lines with phase times. `tools/check.sh` gives a test more frames when its .gd starts with
  `## check-frames: N` (this one 26000).
- **Belfry fades**: `NEAR_FADE_R` 3.0 (all cam_fade nodes thin to 0.6 near the fight camera); nave wall piers are
  `NavePier0..8` (group `nave_pier`, `belfry_set.gd`), faded by `belfry.gd::update_nave_fade()` in the TOP view only
  (they join group cam_fade once CamFade registers them, so `_update_fades` skips group nave_pier). CameraWalls 2 m
  outside the parapet with a gap over the stair (QA12-05). `TEO_KEY_ENERGY` 1.3.
- QA12-09 (half): belfry.gd ignores F for a frame after a line closed; `Player._talking_calm()` swallows the Space hop
  while a line is open and no enemy is alive. The real fix (DialogueBox marks the event handled, thistlecombe.gd guard)
  is outside MAIN's files: round 14.
- Saves: `_load_valid()` only accepts HUB / FIELD / BELFRY scenes (QA12-04).
- Chapter end (QA12-13, `belfry.gd`): the end card starts 1 s after Mirela's closing lines are read (DialogueBox
  `finished`), F on the card returns to the hub only once it is opaque + 1.5 s ("[F] return" fades in then).
- Owner directive (William msg 37157, 02:54): every player-facing feature must follow how NieR:Automata/Replicant do it in
  real gameplay (`/work/pale-atlas-ops/ref_gameplay/`, LOOP.md "REAL-GAME REFERENCE"); round 14 replaces the compass
  strip + 3D diamond with a square minimap (`loop/iter_14/owner_directive.md`).
- **WEB AUDIO IS SILENT (QA12-15 BLOCKER, found 03:31 after the round-13 deploy; live b1b7953 is affected)**: the
  runtime `AudioServer.add_bus()` in `music_director.gd`, `audio/ambience_director.gd` and `audio/sfx.gd` inserts the
  new JS bus in front of Master on the web, and the following `set_bus_send(i, "Master")` loops Master away from the
  speakers. Native mixing is fine (check.sh green). Fix = ship `game/default_bus_layout.tres` (Master; Music, Ambience,
  SFX −4 dB, all send Master) so no `_ready()` calls add_bus; acceptance in `loop/iter_12/qa.md` "QA12-15"
  (`qa/tools/qa12_graph.py`: every source reaches DEST). "Music: pack loaded" in a shot log does NOT prove sound.
- **Boss camera at the stair head (found in the round-13 web shot, not fixed)**: after a backstep near the stair head
  the lock camera is squeezed to ~1 m (web: Teo culled by the near-hide); the arm hits the stair-head side walls
  (`belfry.gd` `_stair_wall` CSG boxes, layer 1; they only fade visually). Repro + numbers: demo `dodgecam`
  (`godot --headless --path game --fixed-fps 60 --quit-after 3000 -- qa=moth demo=dodgecam`); details in
  `loop/iter_13/dev.md`. A backstep from the first deck metre also drops Teo into the nave TOP camera mid-fight.
- Clip demo `cantor5` (`scripts/qa/demo_driver.gd`): `tools/record_clip.sh cantor5 <dir> qa=moth` (starts him at
  455 hp so stun → guarded → phase 2 + bell fits in ~14 s).

## Session art12 — ART loop iteration 12 (MAIN BUILDER, Opus, 5 Dec 00:21–~02:20; THROUGHPUT v3 with sides 12a/12b)
Brief: `/work/pale-atlas-ops/loop/iter_12/spec.md` (LEAD 11). Report: `iter_12/dev.md` ("Calls I made").
- **Camera fade that renders** (QA11-01: `GeometryInstance3D.transparency` is NOT drawn by the Compatibility renderer;
  never use it for a fade): `scripts/world/cam_fade.gd` (class CamFade). `CamFade.register(n)` once, then
  `set_fade(n, f)` / `ease_to(n, goal, delta)` / `current(n)` / `on_original(n)`. ShaderMaterial nodes get a copy on a
  runtime variant of their shader with `#define CAM_FADE` (only shaders with an `#ifdef CAM_FADE` block: today
  `world_surface.gdshader`): Bayer 4x4 screen-door discard, opaque pass, not in the shadow pass. Pixel proof:
  `tools/assets/look.sh <dir> fade` (dev/look_fade.gd) then `python3 tools/fade_proof.py <dir> <out.png>` (≥ 0.08).
- **Bell chamber** (`story/belfry.gd`): group `cam_fade` = 9 piers, TowerStone0..3 (per corner), roof posts + beam,
  4 stair-head walls (meta `near_fade` 2.0 → 0.6 near the camera); `_update_fades()` (camera→Cantor at 3 heights,
  camera→Teo, camera inside). `CameraWalls` (StaticBody3D, `Layers.CAMERA_WALL` = 7) on the spring arm's mask only
  during the fight (`_fight_camera`), plus the warm "TeoKey" light on the Player. North parapet is one piece (QA11-07).
- **Teo near hide** (`player.gd::_set_near_hidden`, QA11-10): his meshes sit alone on visual layer 20
  (`Player.TEO_VIS_LAYER`); the view camera drops that layer while it is < 0.7 m from his head. Nothing else may use
  visual layer 20 / camera cull masks without checking this.
- **Saves** (`save_game.gd`, QA11-03/04): `_load_valid()` behind has_save()/read(); a broken file is kept as
  `<save>.bad` and Continue is greyed; bad "scene" → hub. `tests/save_test`.
- Sides (own reports `iter_12/side_a.md`, `side_b.md`): 12a title at dusk (`title_backdrop.gd` constants LAMP_ENERGY,
  GLOW_*, SKY_ENERGY, STONE_LIFT…; native look `game/dev/look_title.sh` + `look_title_measure.py`); 12b ambience
  (`scripts/audio/ambience_director.gd`, autoload `Ambience`, `game/audio/amb/`, generator notes `music/gen/`).
- `dev/cover_probe.gd` (not autoloaded): per-frame Cantor coverage by non-faded stone; add it as a temporary autoload
  line in project.godot for a HEADLESS `tools/record_clip.sh moth` run, never commit that line.

## Session art11 — ART loop iteration 11 (BUILDER, Opus, 4 Dec ~22:58–00:45): title backdrop, grass v2, boss deck
Brief: `/work/pale-atlas-ops/loop/iter_11/spec.md` + `visual/` (LEAD 10). Report: `iter_11/dev.md` ("Calls I made").
- **Title** (`scripts/ui/title_backdrop.gd`, class TitleBackdrop, `TitleBackdrop.build(parent)`): a small set built
  only on the plain title (any ?qa= returns first): 320 m Downs plane with its terrain mask, the lit waystone
  (`SaltgrassSet._waystone` + lamp + OmniLight #ffb347 flicker), ~350 blade / 1500 turf / 60 rosette tufts within 22 m
  of the camera (no shadows), a 14 m stone wall, two trees, signpost; own sun (yaw 58) + WorldEnvironment (Downs copy,
  fog #b9bcb4 ×1.3, saturation 0.85). `WorldKit.pale_x = -1.5` while it lives; reset to -100000 in `_on_new`,
  `_on_continue`, `_exit_tree` (both title + backdrop). UI: paper gradient TextureRect, 72 px title + rule, buttons on
  StyleBoxEmpty with a shared ember dot (`_place_ember`), credits plate. Fade-in is driven by `Time.get_ticks_msec()`
  (a tween was still half-way on the software web renderer at 6 s); any key/click skips. `const BACKDROP` switch.
  Test `tests/title_test.tscn` (tris ≤ 60k: 36,952; surfaces 25).
- **Grass v2**: `_blade_tuft_mesh` 20 blades, root/mid half-width 0.018/0.013; `world_foliage.gdshader` solid branch =
  `mix(root_col, tip_col, pow(1-UV.y, 0.8))`, root_col (0.33,0.37,0.24), tip_col (0.54,0.58,0.40); blade root_dark 0.
- **Puddles** (`belfry_set.gd`): 12-point feathered fans (inner ring 70 % a=1, rim a=0), `shaders/puddle.gdshader`
  (fresnel deep→sky; alpha smoothstep(0,1,COLOR.a)). Same rng draw count, so slates/ropes did not move.
- **Wall fade** (`belfry.gd::_fade_walls`, group `cam_fade`): stair passage walls (±1.8,1.5,−22) and north walls
  (±4.75,2,−20.3); AABB+0.3 vs camera→boss and camera→Teo, or camera within 0.9 m → transparency 0.75 in 0.15 s.
- `dev/look_enemies.gd` view `cantor_fight` (9 m, lock-on height).
- Music: P1 skipped (gate closed: no HF_TOKEN, anonymous quota until ~5 Dec 20:45). No call made.

## Session art10 — ART loop iteration 10 (BUILDER, Opus, 4 Dec 21:43–~22:45): stonework, lit horizon, blade grass
Brief: `/work/pale-atlas-ops/loop/iter_10/spec.md` + `visual/` (LEAD 09). Report: `iter_10/dev.md` ("Calls I made").
Live: build 40854f4 = gh-pages 1c034bba (`last_good_pages`; before it 6e5ba7bd = build 0fb0283).
- **Long grass = real blades** (`saltgrass_set.gd::_blade_tuft_mesh`, 12 pointed bowed blades, 36 tris a tuft, same
  footprint + instance count 5,362): `world_foliage.gdshader` got `solid` (no card, no alpha test). Colour matched by
  eye to the old olive cards: vec3(0.27, 0.30, 0.19) (the spec's 0.86/0.88/0.80 was straw-white). `_tuft_mesh` stays (Turf).
- **Scuffs** dirt 0.6 → 0.35, soft edge 0.8 → 1.2 m.
- **Bell chamber**: the 9 opening posts are `chamber/Piers/Pier0..8` (base, octagonal drums turned ±6°, capital +
  abacus + 4-voussoir broken arch springer on the 5 tall ones, a tilted top drum + a fallen drum on the deck by the 4
  short ones); meta `axis`/`top` on each. `BelfrySet.boss_light()` also tweens `fog_sky_affect` 0.5 → 0.15 and fades in
  `HorizonGlow` (open cylinder r 180 m round the chamber, #c4ccd2, alpha 0.55/0.50/0 at y −10/+8/+45; freed in
  `belfry.gd::_drop_into_shaft`). Puddles: unshaded #9aa5ad a0.6 (the spec's metallic mirror read as dark blotches in
  the Compatibility renderer: no SSR, it only mirrors the dimmed panorama).
- **Pier fade** (`belfry.gd::update_pier_fade`, called from `_process`): a pier between camera and Cantor (xz < 0.7 m)
  goes to transparency 0.8 over 0.15 s. belfry_test checks fade + recover, 9 piers, HorizonGlow lifetime.
- **Cantor** (`choir_moth.gd`): stole 0.15 → 0.26 m (tapers to 0.15 at the collar: a full-width band stood out flat at
  the shoulders), stole eyes ×1.6 (0.109 → 0.22 m tall), book eyes ×1.5, 9 ink fold lines, a dark hem disc (hidden as
  soon as the body burns away: `set_dissolve` override), `pale_chalk.gdshader` `hem_shade` (robe 0.18 from y −0.4 to −1.6).
- `dev/look_belfry.gd` now also shoots `bf_chamber_lit*` after `boss_light()` (native check of horizon + puddles).
- Music: ACE-Step call A (`music/gen/acestep_take.py --batch 4`, new) refused: ZeroGPU quota (no HF_TOKEN). Still blocked.

## Session art09 — ART loop iteration 9 (BUILDER, Opus, 4 Dec 20:55–~22:30): the Cantor replaces the moth
Brief: `/work/pale-atlas-ops/loop/iter_09/spec.md` + `visual/` (LEAD 08). Report: `iter_09/dev.md`.
- **The boss is the Cantor** (Parvez msg 36992): `enemies/choir_moth.gd` keeps its class/file name and every fight
  number; new `_build_body()` (hooded robed figure 3.2 m, stole + hymn book with the same 8 eyes, baton, sleeves, hem
  ink strokes, 3 ropes hanging from the world so they stay vertical) and `_pose()` (baton stroke per beat, pitched
  dive, stunned slump + book shut, phase 2 hands on the middle rope with a pull per `ring_bell()`, phase 3 snapped
  stubs). `pale_wing.gdshader` got `eye_aspect` (upright eyes on the vertical stole). Card "The Cantor", lock
  "Cantor", Teo's intro line, `?qa=boss` (alias of `moth`, title screen + shot_web + record_clip know it).
- **Arena ground** (`saltgrass_set.gd`): dirt term 0.12+0.2n, 4 scuffs (`SCUFFS`), mottle 0.8→0.5 globally, 2,900
  short turf tufts inside r 8 m (Turf total 26,901), no long grass inside r 7 m.
- **Bell chamber** (`belfry_set.gd`): `Deck` node under the chamber (puddles, 40 slates, 2 rafters, 3 bell ropes that
  sway); `BelfrySet.boss_light()` switches sky/fog/sun to the chamber's look over 1.5 s when the Cantor wakes, so the
  nave's top camera is unchanged.
- **Camera in Teo's head** (eval 08 SHOULD 5b): `Player._update_near_fade` fades the model to 0.8 under 0.7 m.
- Music side run (art09m): ACE-Step Space refused for ZeroGPU quota; needs `/secret HF_TOKEN` (iter_09/side_music.md).

## Session art08 — ART loop iteration 8, "World B polish: land + light" + the music turn (4 Dec 19:21–20:45, developer run)
Loop files: `/work/pale-atlas-ops/loop/iter_08/{plan,dev,music_research}.md`, shots in `iter_08/shots/<view>/`, A/B clips
in `iter_08/clips/`. Live: build 67a23bb = gh-pages 4bdb60d7 (`last_good_pages`; before it d96067b5 = build 899d43d). First load 37.2 MB over the wire (index.pck 26.9 + index.wasm 10.2), music.pck 25.7 MB; `tools/pack_proof.py` on the live build at 20:00: "Music: pack loaded (music.pck)" after 12 s.
- **THE BOSS MUST CHANGE. Parvez, 20:35 (msg 36992): "can you not make the boss a moth? something else".** Arrived at
  the end of this run: nothing was changed, the live build still has the Choir Moth. What the moth touches and three
  original candidates that keep the fight as built (The Cantor, a drowned choirmaster on bell ropes; a heron; the
  great bell itself): `iter_08/dev.md` section "Boss: not a moth". The bot told him (msg 36993) the next progress
  drop would show the replacement; it will not. First package of round 9.
- **MUSIC IS NOT ACCEPTED. Parvez, 20:09 (msg 36982), on the posted title clip A: "song is still bad, the instrument
  quality is subpar".** Audiobox (7.47 / 7.96 for that clip) does not track his ear: regression alarm only from now
  on. The A/B below ("pick A or B") is overtaken; do not rebuild the Act 1 cues on B. Causes suspected, sources and a
  one-cue plan: `iter_08/music_research.md` section 7 and docs/MUSIC.md (top of "art loop 8"). First step done: the
  Salamander grand (CC-BY 3.0, 16 velocity layers) is in `$PALE_SAMPLES/salamander/` as `sfz:salamander`
  (`PALE_AB=d` in `ab_title.py`); credit it in CREDITS.md + in-game the moment shipped audio uses it.
- **Open after the web shots of the live build (20:08–20:36)**: the middle of the Pale arena is still mostly bare earth
  with dark blotches (turf is kept off trodden ground; the `mottle` patches show under the grey), so eval 07 SHOULD 2
  is only partly met there; the Belfry's outside clumps are one shape and one green; a few long tufts in the
  waystone's shadow render near black; SHOULD 5b (camera in Teo's hair after a dodge by the deck wall,
  `shots/moth/dodge.png`) is untouched.
- **Two changes of direction arrived mid-run (Parvez, 19:25–19:26).** (1) Loop routing v2 (msg 36953): a fable LEAD
  run judges each round and writes the next round's spec, Opus builders implement it (LOOP.md "ROUTING v2"); this run
  handed over to LEAD 08, not to the Opus evaluator. (2) msg 36954: cap 20 iterations, **Act 1 first, graphics and
  music; music "similar to nier music, right now it isnt good enough. use proper tools. search the internet"**
  (MUSIC_BRIEF "NIER SOUND"). No game cue was changed this round; see the music bullets.
- **Teo no longer stands in the well or the waystone (eval 07 SHOULD 1).** The well did have a body (eval said none):
  a box shrunk to 0.85 of the piece, so his capsule stopped only when it touched the ring and limbs and blade went in.
  Now `WorldKit.round_collider(parent, pos, radius, height)` (a cylinder body) keeps him 0.25 m outside the well's
  ring (`ThistlecombeSet.WELL_KEEP_OUT`) and 0.2 m outside the waystone's dressed bands
  (`SaltgrassSet.WAYSTONE_KEEP_OUT`); the waystone's lowest step is low enough to walk over. Tests cast from 16
  directions (`world_test`, `worldb_test`). Use `round_collider` for any round prop: `spawn()` only makes boxes.
- **Downs ground cover (eval 07 SHOULD 2)**: `SaltgrassSet._grass` now builds four MultiMeshes: `Turf` (24 000 short
  tufts of THREE narrow planes, in clumps, shorter where the ground is trodden), `Grass` (~5 400 long saltgrass tufts,
  in drifts), `Rosettes` (~1 200 flat sedge clumps), `Flowers`. Colour per plant from `SaltgrassSet.cover_tint()`
  (olive → straw → grey-green drifts a few metres across); the terrain shader got `grass_tint2` + `mottle` (straw
  drifts, darker hollows; 0 = off, the hub does not use it) and the Downs' ground tint moved from sand to turf green
  so plants and ground read as one cover. Lesson: from the orbit camera two SHORT crossed cards read as "X" marks
  (first try); three planes with a lean do not. Outside the Belfry (top camera) `BelfrySet._reeds` uses only flat
  clumps (`SaltgrassSet._rosette_mesh`), 2 600 of them in drifts along the walls.
- **Hub ↔ Downs grade (eval 07 SHOULD 3)**: hub sun 1.08 → 1.02 with `shadow_opacity` 0.8 and blur 3.0, ambient
  0.92 → 1.0, haze greyer and a little thicker (0.0072 → 0.0084), saturation 0.8 → 0.74, grass / crown / bush tints
  pulled toward grey-olive. `world_test` still wants sun energy > 1.0.
- **Boss card (eval 07 SHOULD 5a)**: `belfry.gd::_area_card(text, boss := false)`; the boss's name prints at 28 px on
  the top edge right of the controls plate and fades after 1.4 s (`belfry_test`). 5b (camera against Teo's head
  after a dodge by the deck wall) is NOT done.
- **Music, measured and not shipped**: `palelib.opera()` (choir on the whole tune, men's drone, solo soprano; Parvez
  18:37 "more choirs/solo opera") on boss / field / hub / title / end lowered Audiobox CE by 0.13–0.24 on every one
  (table in docs/MUSIC.md "art loop 8"). The game keeps the iteration-7 audio. No cue calls `opera()`.
- **Music, tools**: `sfizz_render` built from source (`/work/sfizz/build.sh`, re-run by `~/.setup.sh`);
  `music/src/sfzrender.py` renders a track whose instrument is `"sfz:<name>"` through it; SFZ maps of VSCO 2 CE
  (`SFZ` branch, copied into `$PALE_SAMPLES/vsco2/`) and VCSL (`sfz` branch, CC0: Kawai grand, folk harp, tenor
  recorder, frame drum under `$PALE_SAMPLES/sfz/vcsl/`). sfizz plays these maps 10–20 dB lower than palesampler's
  instruments: the gains in `sfzrender.SFZ` level them; measure every new map with `render(..., verbose=True)`.
- **Music, A/B for Parvez's ear** (`music/src/ab_title.py`, not a game cue): the title tune on an acoustic core
  (grand piano, folk harp, double-tracked solo voice from the first note, recorder; strings + soft choir + a second
  voice for the build). Audiobox CE/PQ, A (in the game) vs B: full 7.47/7.96 vs 7.42/7.78, quiet 7.47/7.46 vs
  7.39/7.82, voice-led stem 6.75/7.02 vs **7.28/7.73**. Without any voice (variant C, `PALE_AB=c`): 7.30/7.82 full.
  So the sampler engine is not what holds the sound back; the two-note solo voice is. Clips:
  `iter_08/clips/title_A_old.mp4`, `title_B_acoustic_sfizz.mp4`.
- **Choice written down for Parvez to overrule**: acoustic core + one close voice as the bed of every Act 1 cue,
  choir and orchestra for climaxes only.
- Not done / next: Act 1 cues re-arranged on the core once Parvez picks A or B; a recorded multi-note solo voice
  (human, CC0 / CC-BY; none found online); guitar; a recorded hall impulse response; boss-deck camera (5b); PWA;
  pwb voussoir patch. If a cue ships with VCSL sounds, add VCSL to CREDITS.md and the in-game credits.

## Session art07 — ART loop iteration 7, "Music B: writing + songs" (4 Dec 17:46–19:46, developer run, restart)
Loop files: `/work/pale-atlas-ops/loop/iter_07/{plan,dev,incident_dev07}.md`, shots in `iter_07/shots/<view>/`,
music QA in `iter_07/music/`. The first dev07 job (15:23) did nothing: it and its three automatic retries all hit
an account usage limit within 90 s (incident_dev07.md); a loop watchdog now reports a silent step (see below).
- **THE WEB BUILD HAD NO MUSIC since the stems moved to `music.pck` (art06) — fixed 18:45.** In the 4.7.2 web
  build `HTTPRequest.download_file` reports success (result 0, http 200, all bytes counted) but the file never
  appears, neither under `/tmp` nor `user://`, so `load_resource_pack` failed: console line "Music: music.pck did
  not load (result 0, http 200)". `Music._on_pack` now takes the body in memory and writes the file itself, then
  mounts it. Proof tool: `python3 tools/pack_proof.py <url>` = open the TITLE page at
  320×180 (fast under SwiftShader, ~30 s) and wait for the console line; the big `?qa=hub` shot is too slow for it
  (one fetch chunk per frame at ~1 fps). Lesson: a "should work" web path is not proven until its console line
  is seen on the live site.
- **Parvez on the Belfry cue (4 Dec 18:37, msg 36898): "more choirs/solo opera".** Done for that cue in this run:
  the choir sings the Belfry tune through the whole full stem, men's and tutti choir louder, a solo soprano takes
  the second half of the tune (full + voice stems). The same direction for the other five cues and the songs is
  open (written into `/work/pale-atlas-ops/loop/MUSIC_BRIEF.md` by another run). The new Belfry render scores LOWER on
  Audiobox (CE/PQ 6.52/7.35; the render before it 6.77/7.57; FluidR3 baseline 6.74/7.42) and was shipped on his word;
  to go back: `git checkout 59f9a30 -- game/audio/music/dungeon.json game/audio/music/dungeon_*.ogg music/src/cue_dungeon.py`.
  Web music proven live at 18:58 on build 899d43d: "Music: pack loaded (music.pck)" after 18 s. Do not lower the solo in the songs
  for the Audiobox score (tried: −5 dB gives CE +0.13 at best; reverted after his message).
- **check.sh is race-proof (eval 06 MUST 1)**: every Godot process of a check runs with its own
  `XDG_DATA_HOME=$(mktemp -d)`, so `user://` (the save file) is never shared with a game, a shot run or another
  check. Proven by running it green while a loop rewrote the real save every 0.2 s.
- **Vocal songs**: `music/src/song_{lantern,lament,kindled}.py` -> `game/audio/music/song_<id>.ogg` + `.json`
  (one mix, no stems, no loop; `palelib.render_song()`, `music/build.sh song_<id>`, ~35 s each). In the game:
  `Music.play_song(id, alone := false)` (own player; the area cue ducks to `DUCK` 0.05, or 0 with `alone`; comes
  back by itself; `song_started` / `song_finished`). Wired: Lantern Hymn in `prologue.gd::_kindle_waystone` and on
  the title screen after 60 s without input; Belfry Lament in `belfry.gd::_drain`; Kindled (sung) in
  `belfry.gd::chapter_end`. A song stops when a fight starts (full layer / boss cue) and on a scene change.
  The [F] on the chapter-end card now sets `Music.auto = true` again (before, the hub kept the end cue).
  Sung on a vowel: no lyrics, no voice model. Details and the form of each song: docs/MUSIC.md "Status (Music B)".
- **Leitmotifs + rhythm**: `palelib.PALE` / `pale_motif()` (Belfry cue, boss cue, Belfry Lament); the Kindling
  head quoted by a horn in `cue_hub.py` and `cue_field.py` (bar 29); bass drum / tambourine / plucked basses in
  the Downs, bass drum + tambourine + snare push in the boss cue.
- **Solo voice v2** (`build_voices.py`): two recorded notes of the same singer (Freesound 315942 G5 and 315856 E5,
  both CC0) instead of one, formants kept when shifting. Lantern Hymn and Belfry Lament stay within 4 semitones of
  a recorded note; Kindled dips to A4 (9 % of its notes are further away); the solo lines of the title and end
  cues lie lower (E4–E5, C4–F5) and are still mostly shifted copies (about 70 % of their notes).
  After changing the voice bank delete `$PALE_SAMPLES/voices/bank/bank_cache.json`.
- The **title cue's stems are the iteration-6 files** (restored): a re-render of the unchanged `cue_title.py` scored a
  hair lower on Audiobox (CE 7.41 vs 7.47), so the old audio stays. A future `music/build.sh title` will replace it.
- **Web**: songs ship in `music.pck` (now ~26 MB, fetched after start; first load unchanged). `Music._init_pack`
  downloads in 1 MB chunks (was 64 KB per frame: at the 1–2 fps of the software renderer the pack never arrived
  inside a shot run); `tools/shot_web.py` waits up to 2 min for the console line that starts with "Music:".
- **UI (eval 06 SHOULD 5)**: the dialogue box hugs the bottom edge (`DialogueBox.BOTTOM`), area cards sit in the
  upper third.
- **Loop watchdog** (ops, not in the repo): `/work/pale-atlas-ops/loop/watchdog.py` runs every 10 min as a script
  schedule and posts one alert in 🤖 Sekre when the current loop step shows no sign of life for 40 min (files in
  `iter_NN/`, `state.json`, commits on the step's worktree). Loop agents touch `iter_NN/heartbeat` with each commit.
- Not done: invented-language lyrics (needs a singing-voice model: excluded by the rules); hub ↔ Downs grade
  match and Downs ground cover (eval 06 SHOULD 3/4, iteration 8); PWA app mode; pwb voussoir patch.
- Lessons: a mix needs its quiet colours lifted by hand: bells, tremolo strings, glockenspiel and single timpani
  strokes came out 20–30 dB under the voices at "normal" velocities (`render_song(verbose=True)` prints the level
  of every track: read it after each render). Audiobox on a 3-minute file runs out of memory under `jobq -m 3000`:
  score songs in 60 s pieces. Two pieces in different keys at once (song over a "ducked" cue) only work when the
  cue is nearly silent, hence DUCK 0.05.

## Parallel sprint par-hub (`phub`) — hub look tuning + draw-call pass (4 Dec 13:50–15:45, shipped as 8eff51a)
Eval 05 SHOULD 4 + 5, Thistlecombe only. Full report: `/work/pale-atlas-ops/loop/parallel/phub.md`, shots in
`/work/pale-atlas-ops/loop/parallel/phub/shots/`.
- **Draw calls: start view 738 → 264 natively (web before: 752; web after: see the report).** `ThistlecombeSet.build()` now ends with
  `WorldBatch.bake(set_root, 32)` (`scripts/world/world_batch.gd`): one mesh per material + 32 m cell, one
  positions-only shadow mesh per cell, kit nodes keep their metas / groups / colliders / lights but lose their mesh
  (meta `batched_surfaces`). Opt out with meta `no_batch` (mill sails, washing sheets, ground, veil); `batch_as` =
  [material, Color] bakes a tint into vertex colours (all crowns + bushes share one leaf material). One orthogonal
  shadow map instead of two splits; trees beyond 40 m and the ground do not cast. Set surfaces 583 → 240.
  Compare any time: `tools/assets/look.sh <out> perf` (and with `PALE_NO_BATCH=1`).
- **Look:** saturation 1.12 → 0.8, contrast 1.14 → 1.04, cooler thicker haze, weaker paler sun with softer shadows,
  olive / sage / ochre tree and grass tints, cobbles at half size (`cobble_scale` 0.92), new solid leaf-clump card
  (`tools/assets/make_leaf_card.py`) with fewer larger cards and a distance cut-off (`far_solid`), washing lines
  with a sagging rope and one folded linen sheet mesh per line (dye per vertex).
- World B gets the new crowns too (same `WorldKit.tree/bush`); it is NOT batched yet: `WorldBatch.bake(root)` at
  the end of `SaltgrassSet` / `BelfrySet` builds should work the same way (mark moving / object-space things `no_batch`).
- Not done: triangles did not drop (≈430 k at the start view, the cells are coarser than per-object culling);
  the people are now the biggest share of hub draw calls (76 surfaces, drawn again in the shadow pass);
  combat + moth clips: see the report (queued last, the shared queue was full all sprint).
- Gotchas: anything added to `Village` after `build()` is not batched; `world_test` now checks batches and a
  220-surface budget for the set; vertex colours are 8-bit, so tints baked with `batch_as` must stay ≤ 1.

## Session pchr — parallel sprint "par-chars", character polish (4 Dec 13:50–15:50, roadmap item 9 pulled forward)
Report: `/work/pale-atlas-ops/loop/parallel/pchr.md` (done / not done / tri counts), shots in
`/work/pale-atlas-ops/loop/parallel/pchr/shots/`. Later runs: do not redo what is marked done there.
- **Eyes are a shader now** (`game/shaders/eye.gdshader`): `tools/assets/build_character.py` rebuilds every eyeball
  as a front half with projected UVs ((0.5, 0.5) = straight ahead) and puts the lid's skin colour in the vertex
  colour; iris colour + radius per person (`Npc.CAST[..]["iris"]`, Teo in `player.gd::_build_model`).
- **`FaceLife`** (`scripts/actors/face_life.gd`, `human.face`): blink timer (2.2–6 s, 0.22 s per blink, double
  blinks, blink on a big gaze shift), gaze limits 28° / 16°, resting darts. `HeadLook` leaves the eyes what the head
  has not turned yet (`eye_yaw/eye_pitch/eye_valid`), so eyes arrive first. Teo has a `head_look` too
  (`Player._update_gaze`: talk partner, or the locked enemy while moving).
  FaceLife takes its material off the mesh in `_exit_tree`/before delete: a model freed with a surface-override
  material logs "material is null" in the headless renderer and fails `check.sh`. Vertex colours reach a spatial
  shader already converted sRGB → linear in this renderer: write display (sRGB) values or undo it in the shader.
- **Children**: `Npc.CHILD` proportions + `Humanoid.foot_drop` (short legs, model lowered so feet stay down), recipe
  key `"child"` (softer brow ridge / nose / ears). **Cast ≤ ~15k triangles** each via recipe key `"decimate"`
  (needs `pip install pyfqmr`, in `~/.setup.sh`); tubes (skirts, aprons) should stay at 1.0 or they open up.
- **Combat**: heavy cut and combo finisher blend back to guard inside their recovery (`BIG_SETTLE_AT`,
  `BIG_SETTLE_BLEND`). **Scarf** collides with the scabbard (`Scarf.blocker`). Finer cloth weave on all garments.
  Oona carries a rolling pin + cloth (`_prop_baker`).
- Tests: new `tests/face_test.tscn`; `npc_test` budget 15.2k. Look check: `tools/assets/look.sh <out> people` now
  also writes `pp_eyes_open/shut/left`, `pp_pip_eyes`, `pp_wren_eyes`.
- Not done (iteration 9): crowd villagers, lip/jaw motion on speech, more than two head shapes, cloth that is not a
  body shell (collars, hems, folds), hit reactions by direction, turn-in-place, hair cards. See pchr.md.

## Session art06 — ART loop iteration 6, "Music A: sound" (4 Dec 13:25–15:25, developer run)
Loop files: `/work/pale-atlas-ops/loop/iter_06/{plan,dev}.md`, shots in `iter_06/shots/`, music QA in `iter_06/music/`.
- **All six cues are real instruments and voices now** (no GM soundfont): own sampler `music/src/palesampler.py`
  over VSCO 2 CE (CC0) + a choir / men / solo-soprano bank built from three CC0 Freesound recordings
  (`music/src/build_voices.py`). `palelib.orchestrate()` adds horns, trombones, tuba, timpani, high violins and the
  choir on the theme to every full stem; `solo_takes()` gives part of a choir line to the solo voice. Details:
  docs/MUSIC.md "Status (Music A)", music/README.md. Raw samples are NOT in git:
  `/work/pale-atlas-assets-src/music/{vsco2,voices}` (`$PALE_SAMPLES`); after a machine rebuild `pip install
  soundfile mido` and `apt-get install rubberband-cli` (only for build_voices.py) are needed again.
- **Music is its own pack**: Web preset excludes `audio/music/*.ogg`; `tools/deploy_web.sh` builds `music.pck`
  with `game/dev/pack_music.gd` and fails if a stem is still inside `index.pck` or any file is ≥ 95 MB; the
  `Music` autoload (`scripts/music_director.gd::_init_pack`) downloads it after start and calls
  `ProjectSettings.load_resource_pack`. `tools/shot_web.py` prints the console line "Music: pack loaded".
  index.pck went 56.4 → 36.6 MB (27.3 MB over the wire; first load with the wasm 37.6 MB, was ~56.9), music.pck ~19 MB.
  Lesson: on a host that gzips (GitHub Pages) the browser already unpacks the body, so the `HTTPRequest` must have
  `accept_gzip = false`, else it fails with result 8 (BODY_DECOMPRESS_FAILED) and the game is silent; a plain local
  `python3 -m http.server` does not show this. Always check the shot_web log of the LIVE build for the pack line.
- **HUD (eval 05 MUST 1)**: the controls hint and the hub quest log are light text on a dark rounded plate
  (`hud.gd::plate()`); `demo_test` checks it.
- Not done here (other runs / later): hub look tuning + draw calls (parallel run phub), PWA app mode (see dev.md),
  vocal songs + leitmotifs + rhythm section (iteration 7).

## Session art05 — ART loop iteration 5, "World A: Thistlecombe" (4 Dec 11:48–13:40, developer run)
Loop files: `/work/pale-atlas-ops/loop/iter_05/{plan,dev}.md`, web shots in `iter_05/shots/`, native renders in
`iter_05/native/`. Owner re-priority (William msg 36600: "why the world scenery is so bad please make it AAA style
world") + eval 04 (32/50) MUST 1 and 2.
- **The hub is a real place now; no CSG block is left in it.** `scripts/story/thistlecombe.gd::_build_world()` only
  calls `ThistlecombeSet.build(self)` (`scripts/world/thistlecombe_set.gd`): ground mesh (flat where Teo walks,
  rolling downs beyond the walls) with the painted cobble / dirt / grass blend, ten houses + bell tower (`HOUSES`
  table: piece, position, extra yaw, size, style; doors turn to the well by themselves), well, two market stalls,
  cart, barrels, crates, hay, bench, five lantern posts (OmniLights without shadows), shop sign "MAPS", two
  washing lines, fences along the west road, dry-stone walls on the old boundary lines (z = +-34, x = 44), 46
  trees, bushes, rocks, 11k grass tufts + wildflowers, sky + sun + haze + grade (`_light`, replaces the scene's
  Environment at run time), the Pale fade (`PALE_X = -22`) and the white veil behind the road.
- **`WorldKit`** (`scripts/world/world_kit.gd`): `spawn()` any kit piece re-surfaced + box collider
  (`"collide": false`, `"shrink"`), `surface(set, tile, tint, opts)`, `tree()`, `bush()`, `lantern_post()`,
  `washing_line()`, `stone_wall()`, `box()`. Details and the shader list: docs/ART.md "World kit".
  Kit models: `game/assets/world/kit/*.glb` (Quaternius, CC0); textures `game/assets/world/tex/*.webp` (Poly Haven,
  CC0) built by `tools/assets/fetch_world.py` + `build_world.py` (raw files in /work/pale-atlas-assets-src/polyhaven).
- **Look check**: `tools/assets/look.sh <out> world` (native, ~1.5 min) renders nine hub views + a parade of every
  kit piece beside 1.7 m posts (`dev/look_world.gd`). Use it before the slow web shots.
- **Dialogue camera (eval 04 MUST 1)**: `Player._talk_spot_ok(yaw)` accepts a two-shot side only if the arm has room,
  a 0.8 m ball at the camera spot touches nothing but the speaker, the speaker is within 0.5 rad of the view centre
  from there and in line of sight (`_sees_talker`). Teo moving or attacking drops the two-shot; the fallback pulls
  back to the normal arm, tips down and swings behind Teo facing the speaker whenever the speaker is off-axis or
  hidden. npc_test: on each of Mirela's waystone lines Teo is moved and swings, then her head must be on screen,
  in line of sight, and the camera >= 1 m from the stone.
  Known rest: the fallback swing can still pass THROUGH the speaker; people hide while the lens is inside them
  (`Npc.LENS_R`, npc_test), so it shows as a blink, not a screen full of coat. Proper fix = swing round the speaker.
- **Lock-on camera (eval 04 MUST 2)**: `Player.lock_pitch()` tips the camera up to the target's height (never below
  `LOCK_PITCH`), and when the arm is squeezed below 60 % the view shifts over Teo's shoulder (`LOCK_SHOULDER`).
  belfry_test locks the Moth from the stairwell mouth and inside the stairwell: on screen 100/100 frames.
- **Second pass (b7bba81)**: the green has an inn (west), a blacksmith (south-east) and a stable (east) instead of
  three repeats of the same cottage, a second stall type, sacks, a laid bonfire by the green, and a **windmill on the
  north down** (`MILL_POS`, sails turned by `scripts/world/spinner.gd`, no collider, trees keep a sight line to it).
  Washing is cloth now (`shaders/world_cloth.gdshader`, sways from the line). **Boss intro locks onto the Choir Moth
  by itself** (`belfry.gd::_auto_lock`, once; Tab still unlocks); `tools/shot_web.py` skips Tab in `?qa=moth`.
- **Downs roads (eval 03/04 SHOULD 3)**: the flat white road wedges and floating "Drowned Belfry ↑" text are gone;
  `prologue.gd::_road_home()` lays `WorldKit.track()` (shader `world_track`: soft broken edges, wheel ruts) and
  `WorldKit.signpost()` finger posts. Look check: `tools/assets/look.sh <out> field` (`dev/look_field.gd`).
- Tests: new `tests/world_test.tscn` (set pieces present, nothing flat-coloured, grass off the cobbles, sky/sun/
  haze on, talk spots free, walk legs start -> Mirela -> west road clear, walls solid). npc_test's wall test no
  longer starts on the well.
- HUD and quest log text in the hub are light with a dark outline (the sky is no longer white).
- Not done / next: Saltgrass Downs and the Belfry still have their old look (World B and C: reuse `WorldKit`,
  `world_terrain`, the grass MultiMesh and `_light`); flat VFX; no chimney smoke or birds; grass does not bend around Teo; the hub's first-load share (see iter_05/dev.md).

## Session art04 — ART loop iteration 4, "The Pale-born" (4 Dec 10:33–11:30, developer run)
Loop files: `/work/pale-atlas-ops/loop/iter_04/{plan,dev}.md`, web shots in `iter_04/shots/`, native close-ups in
`iter_04/native/en_*.png`. Answers eval 03 (33/50): SHOULD 1 (enemies), 2 (dialogue camera), 3 (name tags).
- **Enemies are models now, all our own, built in code.** `scripts/enemies/pale_mesh.gd` (class `PaleMesh`):
  `loft(rings, seg, sub)` = a tube along a Catmull-Rom curve (ring = `[centre, half-width, half-height, ink]`),
  `ellipsoid()`, `membrane(lead, trail)` for wings, `commit()` → ArrayMesh. Vertex colour red = ink amount.
- **Shaders** (`game/shaders/pale_*.gdshader`, unshaded): `pale_chalk` body (hatching in shade, ink rim, dry-brush
  `dry`, `bands`), `pale_hull` boiling outline (`next_pass`, inverted hull; `fog_disabled` and never thinner than
  `min_px` × distance, so the line survives the Pale haze and distance while the chalk body does take fog), `pale_wing` (veins, up to three
  eye-spots per wing with `eye_open`, flap `bend`). All share `tell` / `flash` / `dissolve` / `seed`.
- **`Enemy`** (`enemy.gd`): `chalk(params, outline)` makes a tracked material, `track(m)` registers any other,
  `part(parent, mesh, pos, mat)` puts a mesh on a joint. `_physics_process` pushes `tell` and `flash` to every
  material; `_on_died` runs `set_dissolve` 0→1 in `DISSOLVE_TIME` (0.55 s) and then frees the node. AI, damage
  numbers and hitboxes are untouched.
- **Chalk Hare**: torso, head, two ears, two forelegs, ONE hind leg + an ink scribble where the other should be;
  `_process` poses hop / wind-up crouch (ears flat) / lunge stretch / sit-up. **Smudge**: wobbling ink core, nine
  dry-brush strokes orbiting (faster before it fires), three drips. **Choir Moth**: banded body, feather antennae,
  six legs, four wing membranes on two flap joints, eight eye-spots (`eye_open`, `open_eye_count()`) that blink and
  close for good as health drops.
- **Dialogue two-shot** (`player.gd`): `set_talk_focus(node)`; while set (orbit camera, no lock-on, Teo standing)
  the camera eases to 0.85 rad off the Teo→speaker line on the side it was already on, pitch −0.16, arm 5.0 → 2.9 m,
  frame dropped 0.5 m (`TALK_DROP`, via `v_offset`) so both stand above the dialogue box; pitch + arm return in
  0.9 s after. `_talk_room(yaw)` ray-tests each side every 0.4 s: blocked side → the other one, both blocked → no
  two-shot. `Npc._process` sets and clears the focus for its own conversation.
- **Shots and lane in the same hand**: `GlyphShot._mesh_for` (white = chalk ball + ink line, dark = ink blot +
  boiling pink line, same radius), hare lunge lane = `shaders/pale_lane.gdshader` (uniform `alpha`). The hub talk
  prompt sits at the bottom centre like the Belfry's.
- **Name tags** (`scripts/ui/name_tag.gd`, class `NameTag`, `NameTag.make(text, height)`): smaller, depth-tested,
  fade out inside 3.4–5 m of Teo and whenever the dialogue box is open. Used in the hub and for field Mirela.
- Tests: new `tests/enemy_test.tscn` (25 checks); `npc_test` gained the two-shot and name-tag checks.
  `tools/assets/look.sh <out> enemies` renders the close-ups (`game/dev/look_enemies.gd`).
- **Known gaps**: the Smudge's warning ring (feel_test reads `_ring_mat.albedo_color`), the Moth's shockwaves and
  ember shots are still the old flat shapes; the Smudge has no "eye" (planned, dropped);
  the hare's gait is posed parts, not a rig (fine at game distance, stiff in a close-up); enemies make no sound;
  budget housekeeping from eval 03 SHOULD 4 (decimate the cast) and children's proportions are iteration 5.
- Note for the next run: the machine was rebuilt at 10:33 on 4 Dec; `godot` and Xvfb were missing until
  `~/.setup.sh` ran again. If `godot` is "not found", link `/work/godot/bin/Godot_v4.7.2-stable_linux.arm64` to
  `/usr/local/bin/godot` and `apt-get install -y xvfb libgl1-mesa-dri`.
- Shipped: game at main `08378da` (later commits are docs only), gh-pages `3fdd02c` (previous: `f71d406` =
  iteration 3), `index.pck` 49.5 MB (enemies added 46 kB: code and shaders only). Report for the evaluator:
  `/work/pale-atlas-ops/loop/iter_04/dev.md`; five-view shots in `iter_04/shots/`, clips in `iter_04/clips/`.
- Next (PLAN.md): 5 = character polish (decimate, faces, blink, children), 6–7 = music.

## Session art03 — ART loop iteration 3, "People" (4 Dec 09:21–10:30, developer run)
Loop files: `/work/pale-atlas-ops/loop/iter_03/{plan,dev}.md`, web shots in `iter_03/shots/`, native look shots in
`iter_03/native/pp_*.png`. Order of work follows Parvez (msg 36502: characters first, then music): PLAN.md re-priority.
Answers eval 02 (31/50): SHOULD 1 (people), 2 (Teo's face), 3 (light attack recovery), 4 (scarf in the roll).
- **The cast are humans.** `game/assets/characters/{mirela,oona,pip,wren}/` built from
  `tools/assets/recipes/*.json` on the same 65-bone rig (female base body for Mirela, Oona, Wren; the clip library
  plays on it unchanged). Shared folk textures in `characters/shared/folk_*`. Table with heights, looks and
  triangle counts: `docs/ART.md` → "The cast".
- **`Npc`** (`scripts/actors/npc.gd`, class Npc): `Npc.create("Mirela")`, `place(pos, yaw)`, `face(point)`,
  `set_talking(on)`. `Npc.CAST` holds scale, idle/talk clips, bone proportions and props per person. It watches the
  DialogueBox itself: talk clip while `current_speaker` is this person, body turns to Teo for the length of the
  conversation, back to `home_yaw` when he walks off. Capsule StaticBody3D on Layers.WORLD. Props in code:
  Mirela's eye patch + strap (Head) and satchel with map rolls (pelvis, strap on spine_02).
- **`HeadLook`** (`scripts/actors/head_look.gd`, SkeletonModifier3D): neck 35 % + head 65 % toward a target, ±62°
  yaw / ±24° pitch, eased; gives up when the target is behind. The modified pose is reverted after skinning, so
  tests read `applied_frames` and `yaw`, not the bone pose.
- **Hub** (`thistlecombe.gd`): `PEOPLE` table (talk spot → [name, offset, home yaw]); `_make_npc` puts Npc humans
  under the three talk spots (greybox only as fallback when a character file is missing); `_turn_teo_to()` turns
  Teo to the person he talks to. **Field** (`prologue.gd`): Mirela at the waystone is the same Npc.
- **Builder** (`tools/assets/build_character.py`): `body`, `face` morph, `brows` thin/level, `slim.chest`,
  `"kind": "tube"` garments (skirts, coat skirts, apron), skin albedo `fx` (heal/tone/line), shared textures, hair
  fitted by Head joint. Keys documented in `tools/assets/README.md`.
- **Teo's face**: stubble painted out of the albedo, narrower jaw and chin, thinner/leveller/lighter brows, softer
  skin normal. Same file layout as before (`teo/teo.gltf`).
- **Feel** (`player.gd`): a lone light attack blends to `Sword_Idle` as soon as the chain window opens with nothing
  buffered (`_early_recover`), instead of holding the end pose; LIGHT/HEAVY tables untouched. Scarf: `Scarf.tuck`
  (0..1) pulls the tail toward the spine while rolling so it no longer whips over the head.
- Tests: new `tests/npc_test.tscn` (cast files, four humans in the hub, no greybox, rig, heights, props, head look,
  talk clip only on own lines, body turn + return, Teo turns, field Mirela). `tools/assets/look.sh <out> people`
  renders the cast close-ups (`game/dev/look_people.gd`).
- **Known gaps**: triangle counts 16.8k–18.9k per human (target 15k); children are scaled adults (head ×1.4) and
  still read as small adults up close; nobody blinks or sits; boots have a rounded toe cap (`toe_cap`) but no sole or heel;
  faces differ by hair, skin retouch and jaw only; name tags are the old Label3D; scabbard is not a scarf collider.
- Shipped: game at main `ad4d3b8` (later commits are docs only), gh-pages `f71d406` (previous: `95d4164` = `26fbba3`,
  and `78fa146` = iteration 2), `index.pck` 49.5 MB (was 30.0; four characters, textures in S3TC + ETC2). Report for
  the evaluator: `/work/pale-atlas-ops/loop/iter_03/dev.md`; five-view shots + bursts in `iter_03/shots/`.
- Next (PLAN.md): iteration 4 = enemies as models, 5 = character polish (decimate, faces, blink), 6–7 = music.

## Session art02 — ART loop iteration 2, "Combat animation pass" (4 Dec 08:14–08:50, developer run)
Loop files: `/work/pale-atlas-ops/loop/iter_02/{plan,dev}.md`, web shots in `iter_02/shots/`, native look shots in
`iter_02/native/`. Answers eval 01 (28/50): MUST 1 + SHOULD 1–4, small part of SHOULD 5.
- **Swing timing** (`player.gd`): `ATTACK_CLIPS[key] = [clip, speed, contact time in the clip]`.
  `Player.attack_clip_start(key)` starts the clip at `contact − speed × (windup + 0.35 × active)`, so the fastest
  blade frame lands inside the active window. LIGHT/HEAVY tables, dodge time and i-frames are unchanged. Contact
  times are measured, not guessed: `Humanoid.blade_contact(h, clip, grip)` (peak tip speed), dev tool
  `godot --headless --path game -s dev/contact_times.gd`. Re-measure when a clip, the grip or `MODEL_SCALE` changes;
  `anim_test` fails if table and measurement drift apart or a contact leaves its window.
  `Humanoid.play(..., then)` queues a follow-up clip (`Sword_Regular_A_Rec`, `_B_Rec`).
- **Dodge**: `Roll` from 0.26 s at 2× (the dive) + 0.14 s tail that holds unless the player sprints on.
  **Jump**: `Jump_Start` (from 0.3 s) → `Jump`; `Jump_Land` when touching down slower than 2.5 m/s.
  **Cast**: `Spell_Simple_Shoot` only when standing (running cast needs an AnimationTree upper-body layer).
  **Hit**: `Hit_Head` when knockback > 6, else `Hit_Chest`.
- **Afterimage** `scripts/actors/afterimage.gd` (class Afterimage): pool of 6 ghost copies of the character scene,
  bone poses copied at spawn, rim-lit alpha shader (not additive: additive vanished on the white Pale), amber on a
  dodge, brighter and longer on a perfect evade. Ghosts have no sword or scarf.
- **Blade trail** `scripts/actors/blade_trail.gd` (ImmediateMesh ribbon, 0.16 s life, fed in `_feed_trail`).
- **Scabbard + shorter blade** (`wickblade.gd`: `BLADE` 0.88, `build_scabbard()`, `hand_xf()`); back slot is steeper
  and higher: sheathed tip 0.68 m, knees 0.51 m. The scabbard stays on the back when the blade is drawn.
- **Arms in**: `ADDUCT=0.65` in `tools/assets/build_all.sh` → idle 16° → 6°, jog 27° → 14°, sprint 29° → 17°.
- **Teo reads younger**: `Player.PROPORTIONS` bone scales (head 1.07, clavicles 0.88 with the upper arms scaled
  back), set by `Humanoid.set_proportions()`; clips key only rotations, so the scales persist (tested).
  The ragged scarf shell is gone from the recipe; `scripts/actors/scarf.gd` (class Scarf) builds two neck wraps, a
  knot and a 7-point verlet tail that collides with a capsule along the spine. Tunables at the top of the file.
- **Field mood (small)**: `main.tscn` sky gradient cooler at the top, mild contrast (`adjustment_contrast` 1.06).
- `tools/burst_web.py <url> <out> [dodge|light|heavy|jump] [frames]`: consecutive rendered frames of the web build
  around one input (hooks requestAnimationFrame, copies the canvas after each frame). Use it for anything shorter
  than ~1 s: a Playwright screenshot takes 2–5 s on SwiftShader, so `shot_web.py`'s `dodge.png` + `dodge2.png` land
  after the dodge and its afterimages are over. `shot_web.py` got a 120 s default timeout (first frame ≈ 25 s). `game/dev/look.gd` has a
  new 18-shot plan (swing contacts, roll, jump start/top/land, cast, front/back/side sheathed).
- Tests: `tests/anim_test.tscn` grew from 34 to ~59 checks (contact in window for every swing, afterimage spawns
  and fades, trail segments, scabbard, arms, proportions, scarf trails and hangs, jump start/land, cast, hit).
- Shipped: game at main `846aa6d` (later commits are docs only), gh-pages `78fa146` (previous: `e88d945` = `b7908ef`,
  and `daacede` = iteration 1), `index.pck` 30.0 MB (unchanged size). Report for the evaluator:
  `/work/pale-atlas-ops/loop/iter_02/dev.md`; five-view shots + frame bursts in `iter_02/shots/`.
- Note for reading stills: `Sword_Regular_A` is a rising cut from a deep lunge that ends with the blade up; B starts
  from that pose and C follows, so a single light attack shows a low lunge with the blade overhead for ~0.3 s
  (follow-through + `_Rec`). That is the clip, not a bug.
- GitHub Pages took 8 minutes to publish `78fa146` (normally ~35 s; Actions was degraded). Check
  `gh api repos/sekrekorporat/pale-atlas/pages/builds/latest --jq .status` before assuming a deploy failed.
- **Not done / next**: turn-in-place; directional hit reactions; cast while moving; `Sword_Regular_C` and
  `Sword_Attack` have no recovery clip; scarf tail can clip the scabbard; Teo's face texture is still the pack's
  adult face (iteration 3 with Mirela + the folk); scenery/lighting are roadmap items 4–7.

## Session art01 — ART loop iteration 1, "Pipeline + Teo" (4 Dec 07:00–07:50, developer run; Parvez: "go AAA")
Loop files: `/work/pale-atlas-ops/loop/` (LOOP.md, PLAN.md, state.json, iter_01/{plan,dev,eval}.md, shots/).
- **Art bible** `docs/ART.md` (mood, palette with hex values, character rules, animation rules, guard-rails).
- **Asset pipeline** `tools/assets/` (README there): `itch_get.py` (free itch.io packs without an account),
  `gltfio.py`, `build_character.py` (recipe → dressed character: clothes are skinned shell meshes generated from the
  body by bone weights + height, body slimmed, hair merged, skin under clothes removed), `build_anims.py`
  (world-space retarget of the animation library onto the base rig), `build_all.sh`, `preview.gd` (turnaround),
  `look.sh` (in-game PNGs in ~1–2 min with native Godot + llvmpipe under Xvfb; `game/dev/look.tscn`).
  Raw packs (CC0, Quaternius: Universal Base Characters, Universal Animation Library 1 + 2) are in
  `/work/pale-atlas-assets-src`, not in git. CREDITS.md has all three.
- **Teo** `game/assets/characters/teo/` (≈14.8k tris, 65 bones, skin 1K albedo/normal/roughness; jacket, trousers,
  boots, belt, bracers, ember scarf from `tools/assets/recipes/teo.json`), clips in
  `game/assets/characters/anims/humanoid_anims.gltf` (31 clips, 1.5 MB). Godot drops the `_Loop` suffix: the clips
  are `Idle`, `Walk`, `Jog_Fwd`, `Sprint`, `Jump`, `Idle_Talking`, `Sitting_Idle`, ...
- **Code**: `scripts/actors/humanoid.gd` (class Humanoid: `create(path, scale)`, `play(clip, blend, speed, from,
  restart)`, `attach(bone)`, one shared AnimationLibrary), `scripts/actors/wickblade.gd` (sword + courier lantern
  from primitives). `player.gd`: `_build_model()` hides the capsule (`Body/Mesh`, `Body/Nose`, old box blade stay in
  the scenes, hidden), `_animate_model()` picks Idle/Walk/Jog/Sprint/Jump by state + speed, one-shots start with
  their state (`ATTACK_CLIPS` table, Roll, Hit_Chest, Death01). The wickblade is slung on the back
  (`spine_03`) and drawn into `hand_r` on attack/hit for `SWORD_OUT_TIME` 5 s (`Sword_Idle` while out).
  Hit logic, windows and the slash arc are unchanged. Dodge no longer squashes the body or leaves capsule ghosts.
  Locomotion playback speed = real speed / the clip's measured stride speed (`STRIDE_WALK/JOG/SPRINT` in
  player.gd, measured with `tools/assets/stride_speed.py`), so feet do not slide. Re-measure when a clip or
  `MODEL_SCALE` changes.
- Glow enabled in the three scene environments, emissives only (`glow_hdr_threshold` 1.25, `glow_bloom` 0): ember
  strip, lantern and waystone lamps bloom, the white Pale does not wash out. Unshaded chalk enemies (≈1.1) stay
  crisp; their hit flash and telegraph pulse bloom. Keep emission energy ≥ 1.5 on anything that should glow.
- Jump loop uses running arms (`Jump_Loop^Jog_Fwd_Loop@0.20@0.85` in `tools/assets/build_all.sh`): the library pose
  with both arms spread read as a T-pose.
- Gotcha fixed: Godot re-imports a `.gltf` only when the `.gltf` file itself changes. A rebuild that changed only the
  `.bin` (same layout, new key values) kept the stale imported scene, so the first two art01 deploys still showed
  the old jump pose. `gltfio.save()` now writes the `.bin`'s sha1 into `asset.extras.bin_sha1`.
- Clothes carry own tiling detail maps (`tools/assets/make_details.py` → `game/assets/characters/shared/`: twill weave
  + leather grain, albedo + normal 512 px, tiled over the body UVs with KHR_texture_transform → `uv1_scale`).
- Character textures are VRAM-compressed with mipmaps (`tools/assets/fix_imports.py`; project now imports S3TC and
  ETC2). After adding a texture: `godot --headless --path game --import`, `fix_imports.py`, import again.
- Test: `tests/anim_test.tscn` (34 checks: rig, clips, state → clip for idle/run/air/light/heavy/dodge/hurt/dead,
  jump pose, draw + sheathe). All older tests unchanged and green.
- Shipped: game at main `66a94a4`, gh-pages `daacede` (previous builds: ac26dd7, d1e8f23, and e7022f4 = last one before
  the art pass), `index.pck` 30.0 MB (20.1 MB before). Report for the evaluator:
  `/work/pale-atlas-ops/loop/iter_01/dev.md`; QA shots of the five views in `iter_01/shots/`.
- Look check without the web export: `tools/assets/look.sh <out_dir>` (≈2–3 min, 15 PNGs: idle, run, three lights,
  heavy, roll, jump, face, sheathed). Do not run it while `shot_web.py` is running: both starve on this CPU.
- **Not done / next (iteration 2 = combat animation pass)**: swing clips are only time-scaled by eye
  (`ATTACK_CLIPS`), not frame-matched to wind-up/active/recover; no Jump_Start/Jump_Land; roll is the middle of
  `Roll` at 2.6×; no mesh afterimage; garments are one colour × a tiling detail map (no seams, pockets, stitching yet);
  Teo's face is the pack's adult male face; Mirela/NPCs/enemies are still greybox.

## Session show1 — clip recorder + demo driver (4 Dec 06:49–07:30, background job for Parvez msg 36448)
Scope note: this run was cut to "record + post clips only" at ~06:58 because the art pass (Parvez msgs 36461/36463:
human-like characters, real scenery) now runs as its own developer ⇄ evaluator loop (/work/pale-atlas-ops/loop/LOOP.md).
- **Native video recording works** (no display on this box): `tools/record_clip.sh <demo> [out_dir] [qa_flag]`.
  Recipe: `LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3
  --write-movie out.avi --fixed-fps 30 --resolution 1280x720 --quit-after N -- qa=<flag> demo=<name>` (Mesa llvmpipe,
  GL 4.5; xvfb + libgl1-mesa-dri are in ~/.setup.sh). Movie Maker renders offline, ~195 ms/frame alone (a 20 s clip
  ≈ 3.5 min; two at once ≈ 2× slower). The AVI is MJPEG **with the game's audio** (Music autoload plays for real because
  the display server is x11, not headless); the script converts to H.264 yuv420p + AAC + faststart (1–2 MB per clip).
  `HEADLESS=1 tools/record_clip.sh <demo>` runs the same timeline headless in seconds (prints `[demo t] ...` notes):
  use it to debug a timeline before paying for a render.
- **Start-up crash**: two Godot instances started in the same second on this project both died with
  `The caller thread can't call the function propagate_notification()` + signal 11 and a 0-byte AVI. The script
  retries up to 4 times (success = log has "Done recording movie"); start parallel recordings a few seconds apart.
- **Demo driver** `game/scripts/qa/demo_driver.gd`, autoload `Demo`, inert unless the user arg `demo=<name>` is given
  (`set_process(false)`, `active == false`). Uses its own save `user://demo_save.json`, `seed(7)`, presets story flags,
  then plays a timeline with `tap(action)` (InputEventAction), `steer()/walk_to()` (camera-space move_* strengths for
  orbit/top/side cameras), `cam_to()`, `read_dialogue()`, and a small combat bot `fight()` (lock on, close in,
  light×3 + heavy, embers at range, dodge on a hare's LUNGE). Demos: `title_hub` (title → New game → Mirela),
  `combat` (qa=arena), `waystone` (qa=field, colour flood), `belfry` (qa=belfry, braziers I/II/III, water drains),
  `moth` (qa=moth: ember stun, sword combo, phase 2 shockwave jumps), `shaft` (qa=moth: forces phase 2 → 3, collapse
  into the side-view shaft, kill, strokes drifting up). `moth`/`shaft` nudge boss hp so the phases fit a 15 s clip:
  they are showreels, not balance tests. Ends with `get_tree().quit()` so the movie file closes.
- **HUD** (`scripts/hud.gd`): controls card rewritten (no more "combat prototype (phase 1)"), fades out fully after
  ~14 s; field intro lines only in the Saltgrass field scene (they used to print over the Belfry/boss); the
  fps/pos/cam/state line only with `qa=debug`; whole card hidden while a demo runs.
- **Belfry**: `_area_card()` now replaces the previous card (the boss title used to print over "The Drowned Belfry"
  on `qa=moth`).
- Six clips sent to Parvez 07:16 (album msgs 36468–36473 in 🤖 Sekre, reply to msg 36448); copies in
  /work/pa_show/clips/. The belfry demo retries each brazier until it burns (a press eaten by a dialogue line made
  the first take light II before I, i.e. the wrong-order reset). MJPEG from Movie Maker is full-range (yuvj420p):
  the script converts to TV-range yuv420p.
- **For the art loop (not started here)**: CC0 sources already found. (1) Quaternius *Universal Animation Library*
  (CC0, Godot-ready glTF, ~4 MB: idle/walk/jog/sprint/roll/sword combos/hit/death...) at
  github.com/J-Ponzo/gltf-universal-animation-library (`glTF/AnimationLibrary_Godot_Standard.gltf`); UAL1.glb/UAL2.glb
  also in github.com/kirbycope/godot-npc-village `assets/quaternius/animations/`. (2) Humans on that same rig:
  Quaternius *Modular Character Outfits – Fantasy* (CC0; Male/Female Ranger, Peasant, Noble, Wizard, Knight + heads,
  hair, 1K textures) in kirbycope/godot-npc-village `assets/quaternius/characters|heads|hair/` and
  kirbycope/godot-3d-player-controller-v2 `assets/modular_character_outfits/`; *Universal Base Characters* in
  ryanfitzpatrickio/threejs-playground `assets-source/universal-base-characters/gltf/`. Verify each pack's licence
  file + quaternius.com page before committing, and log in CREDITS.md. (3) Already downloaded, NOT in git:
  /work/pale-atlas-assets-src/quaternius_mirror/ (8.8 MB GLB: medieval village houses/well/fence/cart/bell tower,
  nature trees/bushes/rocks/grass/wheat, Deer; plus older "Ultimate Modular Men/Women" bodies, which have a skeleton
  but **no animation clips**, so prefer the UAL-rig outfits above). Mirror: github.com/trebeljahr/quaternius-showcase
  `public/glb/<pack>/<Model>.glb` (file list in /work/pale-atlas-assets-src/qtree.txt). poly.pizza is behind
  Cloudflare here.
- Known gaps: combat demo rarely triggers a perfect evade (bot dodges when a hare is in LUNGE within 4.2 m; it is
  leashed to 12 m around the arena centre and circles + throws embers when only far enemies are left);
  the side-view shaft reads dark and small in the clip (camera far, little contrast): worth a light + a closer SIDE
  camera in the art pass. Still open from g4's list: `?qa=shaft`, chalk herons, played chapter hook at Saltgrass,
  Mirela NPC on the Belfry stairs, hedged SideLane, then P4.

## Session g4 — GAME track G4, P3 vertical slice part 2 (4 Dec 06:10–06:40, scheduled run)
- **Drowned Belfry** `scenes/belfry.tscn` (copy of the hub scene shell, darker env) + `scripts/story/belfry.gd` (node
  "Belfry", greybox in code). Music picks the **dungeon** cue from the file name. Reached from Saltgrass by the new
  **north road** (prologue.gd: pale road + sign "Drowned Belfry ↑"; z < −56 → `Save.travel(Save.BELFRY)` once
  `saltgrass_lit`, else Teo is pushed back). Leaving the Belfry south (z > 3.6) → field. `Save.BELFRY` const added.
  QA: `?qa=belfry` (entrance), `?qa=moth` (water drained, start on the stairs below the bell chamber).
- Layout (all along −Z): flooded nave x −8..8 / z 2..−20 + vestry x 8..14 under ONE TOP CameraZone (`belfry_top`);
  translucent water plane at knee height with 6 floating pews; stair gate in the north wall; stair passage; open
  bell chamber at (0,0,−33) (orbit camera, broken-roof beams, great bell + 2 small ones, parapets); below it the
  **shaft lane** at y −14 (SIDE CameraZone `belfry_shaft`, back wall, rubble steps, dark water below).
- **Brazier puzzle**: three braziers with I / II / III on their plinths (I east-north, II west-south, III west-north).
  F within 2.4 m lights one (prompt "[F] light the brazier (II)"). Right order → water tweens down, gate drops, flag
  `belfry_water_low` (instant on reload). Wrong one → "hsss", all go out, Teo line. 2 Smudges in the nave until drained.
- **Satchel** (vestry, x 11 z −9): before draining Teo only sees leather under the water; after, F picks it up →
  N.H. initials + the letter to "A." that breaks off ("If the light is the thing that's hungry, then—"), flag
  `belfry_satchel`.
- **Choir Moth** `scripts/enemies/choir_moth.gd` (class ChoirMoth extends Enemy, group "boss" → Music boss cue,
  240 hp, gravity 0, sketched wings with blinking drawn eyes). Wakes when Teo enters the chamber (z < −24); respawn
  point moves to the chamber door. P1 (> 2/3 hp): circles r 7 at 3.2 m, wingbeat fans of 5 aimed shots alternating
  white/dark, pink-pulse wind-up then dive every ~5 s. `health.invulnerable` = true: swords can't reach it; an
  **EmberShot** that touches it (evaded signal) **stuns** it 3.5 s: drops to the floor, hits land. P2 (> 1/3): hangs
  low under the great bell, rings every 3.2 s → floor **shockwave ring** (torus, 6.5 m/s to 15 m; hits if Teo's origin
  is < 1.4 m above the floor → jump it) + dark spiral bursts (2 s on / 2 s off). P3: `phase_changed(3)` → Belfry
  `collapse()`: white flash, chamber hidden + collision off, Teo + moth moved onto the shaft lane (side view); moth
  sweeps the lane at +2.6 m, white 3-shot fans in the lane plane, dives along the lane.
- **Death**: 16 white line strokes drift up 30 m through the roof and fade (seeds toward the Pale), `Music.auto=false`
  + `Music.play("end")`, Teo + Mirela lines ("...Write that down." / "No. Don't."), flags `belfry_moth_down`,
  `mirela_joined`; 6 s later the **chapter-end card** (white screen: "CHAPTER ONE · KINDLING", the waystone glows / the
  horizon is white to the ground, "[F] return to Thistlecombe" → `Save.travel(HUB)`), flag `chapter1_done`. Hub quest
  log now shows "Clear the Drowned Belfry (north road from the waystone)" → "Drowned Belfry cleared ✓".
- Test `tests/belfry_test.tscn` (28 checks: entrance, TOP camera, satchel gated, wrong order reset, prompt, right order
  drains + gate, satchel, boss wakes + group, orbit camera, P1 sword immunity, ember stun + hits land + drops, P2,
  shockwave hits on floor / jump clears it, P3 collapse → shaft + side camera + moth on lane, death flags, Mirela line,
  end card, quest log) → PASS; check.sh all green.
- Not done / next: chalk herons (dive enemy) not built (nave has Smudges only); the Mirela-on-the-stairs is text only
  (no NPC model); the chapter hook is a text card, not a played scene back at Saltgrass (could later load main.tscn
  with a `chapter1_done` horizon wash). Boss numbers are first-pass: tune on a real GPU (dive damage 12, wave 10,
  shots 9; Teo dies in ~10 hits). Ember lock-on helps hit the circling moth: tell players "lantern flare" in a HUD tip.
  Water is only visual (no slow-down). Respawn mid-boss keeps the moth's hp (lenient on purpose).
- Looked at it (Chromium shots 06:16–06:25, local build): nave top-down reads well after the lighting pass (colour
  ambient 0.5/0.56/0.6, fog 0.01 — the sky-ambient version was washed out white); brazier marks are billboard
  Label3D above the bowls so they read from the top camera; moth renders with lock-on + HP; Smudge fire fills the
  nave fast (fine for a dungeon, maybe one Smudge fewer). Known: on fresh-save `?qa=` URLs the field's HUD intro text
  shows over the Belfry (normal play has seen it already). The HUD title still says "combat prototype (phase 1)".
- Live: Pages 5bdaf1c (G4 + fixes). Next run: phase-3 shot (`?qa=moth`, hard to reach in a 2-min shot run; maybe add
  `?qa=shaft` that calls collapse()), chalk herons, played chapter hook at Saltgrass, HUD title/controls card refresh.

## Session g3 — GAME track G3, P3 vertical slice part 1 (4 Dec 04:30–04:50, scheduled run)
- P1/P2 leftovers: none listed in HANDOFF (G2 closed them; by-eye GPU tuning + skeletal animation stay for P5).
- **Title screen** `scenes/title.tscn` + `scripts/ui/title_screen.gd`, now `run/main_scene`. New game (fresh save →
  Thistlecombe) / Continue (greyed without a save; loads the saved area) / Options (Music bus volume slider, Delete
  save). Music plays the **title** cue (scene name). Any `?qa=<flag>` skips it: arena/waystone/side/top/field → field,
  `?qa=hub` → Thistlecombe, so old QA URLs and shot_web.py still work.
- **Save/load** autoload **`Save`** (`scripts/save_game.gd`): one JSON slot `user://pale_atlas_save.json` (IndexedDB on
  web). `data = {version, scene, flags, saved_at}`; `Save.flag(name)`, `Save.set_flag(name)` (writes at once),
  `Save.enter_area(path)`, `Save.travel(path)`, `Save.continue_game()`, `Save.new_game()`, `Save.delete()`. Broken or
  missing files fall back to a fresh game (parsed with `JSON.new().parse`, which doesn't print an ERROR line that
  check.sh would catch). Teo restarts an area at its entrance, so no positions are saved. Flags in use:
  has_lantern, bell_quest, talked_<npc>, saltgrass_lit, intro_seen.
- **Thistlecombe hub** `scenes/thistlecombe.tscn` (Player/HUD/sky copied from main.tscn) + `scripts/story/thistlecombe.gd`
  (node "Hub") builds the greybox in code: chalk hill, ring of 6 flint cottages with roofs around the dry well,
  washing lines, map-shop sign + the bench (for the joke ending later), the west fence whose posts fade to white,
  a white "blank" wall beyond. NPCs in group "npcs": **Mirela** (hands over the lantern → main quest), **Oona**
  (boat-bell side quest), **Children** Pip + Wren (Pale tag; Wren can't find the word "river"). Talk = F within
  2.6 m (prompt label); second talk gives a short repeat line. Quest log top right (`quest_lines()` from Save flags).
  West road (x < −30): blocked with a Teo line until has_lantern, then `Save.travel(main.tscn)`. Area name card.
  Music: hub cue by scene name.
- **Saltgrass waystone lighting** (prologue.gd): the field now starts washed out (Environment adjustment saturation
  0.3 + grey ground); kindling tweens saturation → 1 and the ground → green-gold over 3 s with a gold ring rolling
  out to ~45 m, and sets `saltgrass_lit`. A loaded game with the flag starts lit, no repeat dialogue. HUD intro text
  shows once per save (intro_seen), last line now "Thistlecombe still has its colours. For now."
- Sunken lane = the existing SIDE CameraZone `SideLane` in main.tscn (G2); not yet dressed as hedges.
- Test `tests/slice_test.tscn` (21 checks: save round trip, broken save, title buttons, 3 NPCs, prompt, gate closed/
  open, dialogue, flags, quest log, washed out → restored, loaded-lit) → PASS; check.sh all green.
- Road home: prologue.gd lays a pale road south from the start (sign "Thistlecombe ↓"); z > 52 → `Save.travel(hub)`.
- Next (G4 / later): dress the SideLane as a hedged sunken lane; chalk deer; grey watcher
  on the horizon after kindling; touch/pad prompt glyph for talk (interact is only F; pad A = jump). G4 scenes:
  name them belfry*.tscn so Music picks the dungeon cue, and use `Save.travel()` + flags for progress.

## Session m3 — MUSIC track M3 (+ M2 wrap-up) (4 Dec 04:00–04:15, scheduled run)
- M2 wrap-up: M2 (01:30) was cut off by a sandbox outage mid-render. M3 re-rendered all 6 cues with the M2 mix pass and
  committed them. `music/src/qa.py` now: every stem −15.3…−23.7 LUFS, true peak ≤ −1.5 dBTP, 100–250 Hz share ≤ 19 %
  (title_full was 32 % before), all music OGG = 19.0 MB (budget 25 MB). Voice stems read −15.3 after Vorbis
  (−15.5 before encoding), 0.2 LU over the +0.5 cap — inaudible, left as is.
- `game/scripts/music_director.gd`, autoload **`Music`** (project.godot [autoload]). API: `Music.play(cue, layer="")`,
  `Music.set_layer("quiet"|"full"|"voice")`, `Music.stop(fade)`, `Music.auto`. All 3 stems of a cue start in the same
  frame (sample-aligned) at volume 0 and only their `volume_linear` is tweened; stems are complete alternative mixes,
  so a layer change = crossfade (1.6 s), a cue change = new stems from bar 0 + 2.4 s crossfade, old players stopped +
  freed. Both changes wait for the next bar line (`bar_seconds = 60/bpm × beats_per_bar`, boss 7/8 = 1.5 s).
  Own clock advanced by delta, re-synced to `get_playback_position()` only while that value moves (web sample
  playback may report 0). Own bus "Music" (created at runtime). Keeps playing under the pause menu.
- Automatic hooks (`auto = true`): cue = scene root meta `music_cue` (+ optional `music_layer`), else from the scene
  file name (title / hub, thistlecombe / main, field, saltgrass / belfry, dungeon / boss / end) → main.tscn plays
  **field**. Combat: a living node in group "enemies" within 22 m of the "player" → **full**; back to the base layer
  4 s after the last one. A living node in group **"boss"** switches to the **boss** cue (back when it's gone).
  Scenes with no cue (tests) get no music. **For G3/G4:** name scenes title.tscn / thistlecombe.tscn /
  saltgrass*.tscn / belfry*.tscn or set `music_cue` meta on the root; put the Choir Moth in group "boss"; call
  `Music.set_layer("voice")` for story beats (or set `music_layer` "voice" on a scene) and `Music.play("end")` on
  the chapter-end card.
- Headless: the stems are not `play()`ed (the dummy driver never mixes, so playbacks leaked and check.sh failed on
  "resources still in use"); the clock and fades still run, so tests cover the logic.
- Test `game/tests/music_test.tscn` (61 checks → PASS): every cue json + 3 looping stems whose length = loop, size
  budget, 7/8 bar length, first cue starts at once, layer change waits for and lands on a bar line, crossfade ends at
  full/quiet = 1/0, cue change lands on a bar line + old stems freed, scene meta → field quiet, enemies near → full,
  hold then quiet, boss group → boss cue on a bar line, boss gone → field. check.sh all green.
- Next: by-ear check in a browser with sound (nobody could listen here): web "sample" playback of looping OGG and
  volume tweens, loop seam on title_voice/end_voice (qa seam 0.17–0.20, likely fine), cue loudness balance in game.
  Possible later: invented-language voice line instead of the FluidR3 "aah"; stingers (wave cleared, death).

## Session g2 — GAME track G2, P2 camera modes (4 Dec 02:40–03:05, scheduled run)
- P1 leftovers: none that can be done here (G1 closed the SPEC gaps; only by-eye tuning on a real GPU and skeletal
  animation (P5) remain). Horizon still bright; leave it to the field art in G3.
- Reuse check: Phantom Camera (MIT addon) was the SPEC fallback. Hand-rolled instead because the need is small
  (~100 lines) and it keeps the web build/addon import simple; switch to Phantom Camera if zones need paths/tweens.
- `game/scripts/camera/camera_zone.gd` (class CameraZone, Area3D, group "camera_zones"): `mode` ORBIT/SIDE/TOP,
  `size` box (bottom at the node's y), SIDE: `side_axis` (local, = screen-right), `side_distance` 9, `side_height` 1.6;
  TOP: `top_height` 13, `top_back` 5, `top_yaw_deg`; faint floor tint (`show_floor`); `qa_name` → `?qa=<name>` starts
  inside the zone. `view_transform(p)` = where its camera sits for a player at p.
- Player (`player.gd`, "camera modes (P2)" section): a top_level `view_cam` (ViewCam) is the current camera. It shows
  the SpringArm orbit camera's transform in ORBIT, the zone's transform in SIDE/TOP, and blends over `CAM_BLEND_TIME`
  0.6 s with smoothstep, both ends tracked live (measured max 0.21 m/frame, no pop). Shake now goes on view_cam.
  `enter_cam_zone/exit_cam_zone` keep a zone stack (overlaps: newest wins). Leaving a fixed zone hands its look
  direction to the orbit yaw. `camera_mode_name()` → "orbit"/"side"/"top".
- K2: `_input_dir()` → SIDE = lane axis × left/right only (jump unchanged); TOP = 8-way in the zone's screen basis.
  SIDE lane lock: sideways velocity stripped before move_and_slide, position pulled onto the lane line after.
  Ember shot with no input in fixed modes fires where Teo faces (not along the hidden orbit yaw).
- K3: `toggle_lock()/switch_lock()` do nothing in fixed modes; entering one drops a lock.
- main.tscn: node `CameraZones` with `SideLane` (x 20–40, z 8, back wall + two steps to jump) and `TopRoom`
  (x 43–57, z 1–15, low walls, open west side, a pillar). Row along +X: open field → lane → gap → room.
  QA: `?qa=side`, `?qa=top`.
- Test `game/tests/camera_test.tscn` (21 checks: mode per zone, 0.6 s blend, no pop, camera placement, input remap,
  lane lock, jump, lock-on off/dropped/back) → PASS; check.sh green.
- Known / next: a switch in the middle of a blend starts from the previous mode's live view, not the half-blended one
  (small jump if zones are < 4 m apart; keep gaps). Side-scroll camera ignores walls between it and Teo (keep the
  near side of lanes open, as the sunken lane in G3 should). Next = G3 (P3 part 1): reuse CameraZone for the
  Saltgrass sunken lane (SIDE) and the Belfry rooms (TOP).

## Session g1 — GAME track G1, P1 feel + gaps (4 Dec 00:50–01:10, scheduled run)
- Hare lunge lane (`ChalkHare.lane`, pink ground strip 0.75 × 3.1 m = the real lunge distance): shown only in WINDUP,
  re-aimed every frame, alpha 0.25 → 0.75 as the wind-up runs out; hidden while staggered/dead.
- Strong hits break a hare wind-up (`ChalkHare._on_hit`: kb >= 9 → RECOVER 0.6 s + "break" text). Light hits 1–2
  (kb 3) only stagger, so aggression is rewarded on the finisher/heavy, not mashing.
- Smudge warning ring (`Smudge.warn_ring`): torus that shrinks 2.6 → 0.7 m over the last 0.45 s before a pattern;
  colour from `Smudge.RING_COLORS[pattern % 3]` (white = fan of white shots, grey = mixed ring, violet = dark spiral).
- Enemy hit punch: `Enemy._on_hit` squashes body_root (0.1–0.3 by knockback) and springs back (TRANS_BACK, 0.18 s);
  killed on death so the death flatten tween isn't overridden.
- Pause menu in `hud.gd` (`open_menu()/resume()/return_to_waystone()/is_menu_open()`): Esc / Start toggles it, losing
  pointer lock opens it, clicking outside the buttons resumes. The controls card hides while it's open.
- `tools/shot_web.py` now also writes fight2.png (2.5 s later) and menu.png (after Esc). Verified 00:53 in Chromium:
  menu renders centred, Resume focused, glyph-shots and lock-on fine.
- Tests: `game/tests/feel_test.tscn` (lane, lane aim, break, ring show/colour/hide, menu pause, waystone return,
  resume) → PASS; check.sh all green.
- Next (G2): P2 camera zones (SPEC K1–K4; Phantom Camera is the candidate, see Session 0). P1 left: by-eye tuning on
  a real GPU only. Known: the sky/ground is still very bright at the horizon; hares rarely show their lane in the
  screenshot run because they're far from the player at the shot times (headless test covers it).

## Session m1 — MUSIC track M1 (3 Dec 23:15–23:45, scheduled run)
- Tooling installed and in ~/.setup.sh: `mido` (pip), `fluidsynth` + `fluid-soundfont-gm` (FluidR3_GM.sf2, MIT; in
  CREDITS.md). ffmpeg 7.1 has libvorbis.
- `music/src/palelib.py`: Song/Track (notes as data in quarter beats, tiny seeded humanising), one MIDI per stem,
  FluidSynth render (reverb on, chorus off), keeps the 2nd of two loop passes → seamless loop with its reverb tail,
  one gain per cue (full stem → −16 LUFS), limiter −1 dBFS, OGG q4, `<cue>.json` with exact `loop_samples`.
  `music/build.sh [cue]` rebuilds (~95 s per cue; run cues in parallel).
- Cues done (original melodies, 8 intro + 16 theme + 8 outro bars): **title** D dorian 3/4 66 bpm (87.3 s),
  **hub** G mixolydian 6/8 (45.7 s), **field** E aeolian 4/4 96 bpm (80 s). Stems quiet/full/voice in
  game/audio/music/. Checked: spectrograms (no harsh highs, nothing above ~16 kHz, low end is heavy), peak −1.2 dBFS.
- For M3: loop with `loop_samples` from the json (Godot: AudioStreamOggVorbis.loop = true, loop_offset 0). Start all
  three stems of a cue together and crossfade volumes; they are sample-aligned.
- Next (M2): dungeon/boss/end cues in the same pattern (copy cue_field.py), then the mix pass: tame 100–250 Hz
  (cello/bass/low strings velocities or an ffmpeg `equalizer` in palelib.render), check each stem with ebur128.
  Web size: ~1.35 MB per 87 s stem; 6 cues × 3 stems ≈ 20 MB total → consider q3 if the build grows.
- Fixed during M1: hub full stem had a tambourine on every eighth (hissy band in the spectrogram); now one soft hit per bar.
- Known: FluidR3 choir (prog 52) is a plain "aah"; a real invented-language voice line is still to come. The
  melodies were written note by note here; no by-ear comparison against recordings was possible on this box.
- Not deployed to Pages in M1: nothing in the game plays these files until M3 (music_director.gd).

## Session 0b — P1 combat first pass (3 Dec 23:00–00:40)
- Procedural motion: `Player._animate()` leans the body capsule per state (wind-up back, active forward, dodge/hurt/air poses) and bobs while running. A stand-in until real rigged animation (P5); tune the numbers there.
- HUD: status/lock label moved to y=574 so the 2-line text no longer overlaps the HP bar; the lock prefix is "›" (the default font has no ◇).
- `game/scripts/player.gd` (class Player): states MOVE/AIR/ATTACK/DODGE/HURT/DEAD; `press(action)` is the single
  entry for light/heavy/dodge/magic/jump (keyboard, pad and tests all use it); 0.25 s input buffer; attacks have
  windup/active/recover from the LIGHT/HEAVY tables; hits = arc test against group "hurtbox" each active frame
  (once per swing per target) + `GlyphShot.cut()` on white shots; hit-stop via `Fx.hit_stop` (token-based) + shake.
  Lock-on: `toggle_lock()/switch_lock()`, camera turns to frame the target. Ember shot = `EmberShot.spawn`.
- Combat building blocks in `game/scripts/combat/` (Health, Hurtbox, Layers, Fx, GlyphShot, EmberShot);
  enemies in `game/scripts/enemies/` (Enemy base, ChalkHare, Smudge — built from primitives in code).
- `game/scripts/arena.gd` (node "Arena" in main.tscn at z=-14): endless waves, harder each wave.
- Inputs added: attack_light (LMB/J/X), attack_heavy (RMB/K/Y), magic (E/RB), lock_on (Tab/MMB/R3), lock_switch (Q/LB).
- Tests: `tools/check.sh` now runs Godot with `--fixed-fps 60` (without it headless frames outrun physics time and
  timers; that also broke the old wall-clock hit-stop). `game/tests/combat_test.tscn` loads main.tscn with the
  arena off and checks combo/heavy/dodge i-frames/cut/dark-shot/lock-on/ember (13 checks → PASS).
- Camera fix: CamPitch and Sun now use `rotation_degrees` in main.tscn (the earlier hand-written basis was
  transposed, so the camera looked up from below the player).
- Later in 0b: dodge cooldown 0.12 s; right-stick flick switches lock; waystones (group "waystones") set the
  respawn point and heal 25 hp/s nearby; HUD hurt flash; pause card when the mouse is released after capture;
  arena moved to z=-26 r=11 (it overlapped the healing waystone) and wakes when the player comes within 13 m;
  slash trail = `Player.arc_mesh()` ribbon sized to each attack's arc/reach (heavy is orange); enemies pulse pink
  while winding up (`Enemy.telegraph(seconds)`: hare lunge, smudge pattern). Scene lighting toned down (ground
  0.3 albedo, ambient 0.35) — it was blown out to white, hiding the chalk enemies.
- QA: `tools/shot_web.py "<url>?qa=arena" <dir> 170` → start/moved/combo/fight.png (~4 min under SwiftShader).
  `?qa=arena` (or `-- qa=arena` on desktop) teleports the player next to the arena. Verified 23:25 in Chromium:
  waves spawn, dark shots, combo numbers (20 on the finisher), lock ring, ember 8 dmg, hurt flash.
- Story in the build (23:45): intro text card (HUD, first 9 s); `DialogueBox` (ui/dialogue_box.gd, no autoload —
  it adds itself to the current scene); `story/prologue.gd` (node "Prologue" in main.tscn) places a greybox Mirela
  next to the waystone and plays original lines on beats: first waystone, wave 1 cleared, first death, wave 3 cleared
  (Arena now emits `wave_cleared(wave)`). QA: `?qa=waystone` starts beside the waystone.
- 23:50: perfect evade (`Health.evaded` signal; a hit in the first 0.15 s of a dodge → 0.45 s slow-mo at 0.3×,
  free ember shot, "evade" text; `player.perfect_dodges` counts them), dodge afterimages, `Fx.shards` on enemy
  death, `Fx.text`. The test waystone starts cold (meta "lit"=false) and kindles when Teo reaches it; only lit
  waystones heal/set respawn.
- Next for G1: SPEC P1 open gaps (feel tuning, swing/hit visuals, enemy variety, maybe a proper dodge roll look),
  then P2 camera zones. Music autoload is the M track's job (do not touch music files).

## Session 0 — Phase 0 (3 Dec 2026 22:43–00:43, background job for Parvez)
State: P0 DONE (see SPEC). Live: https://sekrekorporat.github.io/pale-atlas/ (gh-pages branch).
- Godot 4.7.2 official linux.arm64 at /work/godot/bin (symlink /usr/local/bin/godot, re-made by ~/.setup.sh);
  Web templates only in ~/.local/share/godot/export_templates/4.7.2.stable/ (the 1.3 GB .tpz was deleted after
  extracting `web_*`; re-download only if another platform is needed).
- Headless: `godot --headless --path game --import` ~8 s; Web export ~7 s; wasm 39 MB (Pages serves it compressed).
- GitHub token has NO `workflow` scope → pushing .github/workflows is refused. Deploy = `tools/deploy_web.sh`
  (gh-pages branch, Pages build_type legacy). Workflow kept at tools/ci/pages.yml in case William adds the scope.
- Reused: Bombanana conventions (SPEC/HANDOFF, Pages under sekrekorporat, CC0/original only). Checked GitHub for
  Godot 4 third-person/hack-and-slash templates: selgesel/godot4-third-person-controller (MIT, basic; our controller
  is the same idea written fresh, ~70 lines), GDQuest godot-4-3d-third-person-controller (shooter, not melee),
  catprisbrey souls-like (Godot 3.5, MIT), salandered souls-like (custom licence). None is a hack-and-slash base worth
  forking. **Phantom Camera** (ramokz/phantom-camera, MIT, 3.7k stars) has third-person/side/top-down follow modes
  and priority zones: candidate for P2 camera modes.
- Files: game/scenes/main.tscn (test level + player), game/scripts/{player,input_setup,hud}.gd.
  Inputs are registered in code (InputSetup.ensure()), not project.godot.
- Next: P1 combat feel (SPEC C1–C8). Music track runs in parallel (docs/MUSIC.md) and only touches music/,
  game/audio/, game/scripts/music_director.gd, CREDITS.md and the autoload line in project.godot.
