# RIVALS KIT :: control deck - v1.2.1

ESP boxes, aim assist, silent aim and a PlayerGui click scanner for **RIVALS** (Roblox). Single-file ScreenGui script with a Framer-style obsidian control deck (UiKit + InputKit redesigned by Antigravity: layered cards, hairline borders, gradient accent rail, pill toggles with tweened knobs, gradient sliders, hover/press micro-states, drag-anywhere header, RightShift toggle, Esc close).

## Load

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/soltansergiu/rivals-kit-suite/main/rivals_kit.lua"))()
```

## In-game menu

Press **Right Shift** to open/close. Three tabs:

- **Visuals** - ESP master, boxes (render-kit markers with health bars), names, distance, health, FOV ring, line-kit tracer, rigs/NPCs, ESP range, chams, fullbright, watermark, stats.
- **Aim** - aim assist, aim key (rmb / lmb / e / q / shift / caps / always), aim mode (hold / toggle), aim FOV, smoothing, max speed, velocity lead, silent aim, silent wall check, hitbox expander, projectile catch, silent trigger (auto / hold), silent FOV, team check, aim wall check.
- **Extras** - trigger bot, cursor aim, trigger radius, UI scan clicker (button label textbox, auto click, click interval, Scan buttons, Click once).

## How it works

- **Aim assist is on out of the box with a tuned lock.** Defaults: `aim = true`, `aim_key = "always"`, `aim_fov = 180`, `aim_smooth = 30`, `aim_maxspeed = 1200`, `aim_prediction = 0.12`. No key needs holding; the camera snaps onto the nearest visible target inside the FOV ring every frame. In third person it eases the camera with a `CFrame.lookAt` lerp (higher smoothing = faster ease, speed clamped by max speed). In first person it moves the real mouse with `mousemoverel` because Rivals owns the camera there and overwrites `Camera.CFrame`; the mouse delta is measured from the viewport crosshair, not `GetMouseLocation`, so GUI inset can never bias where the camera settles. If the player is actively moving the mouse, third-person easing drops to 55% so it never fights input.
- **Target selection is forgiving.** Players and rigs use Head with UpperTorso / Torso / HumanoidRootPart fallbacks, skip dead humanoids and teammates when team check is on, and wall check accepts grazes / thin cover within 4 studs of the target (same tolerance as public kits). Default aim FOV 180 px around the viewport center; visible in the FOV ring.
- **Silent aim rewrites shoot remotes bluntly.** An `__namecall` hook matches `FireServer` / `InvokeServer` on remotes whose name contains shoot / fire / bullet / gun / shot / damage / attack / swing / throw / melee / cast (plus known names like `Shoot`, `UseItem`, `FireWeapon`) and replaces every `Vector3` argument with the predicted target head position, every `CFrame` with `CFrame.new(target)` and every `Ray` origin with `target`. No trigger gate: it rewrites whenever a target is locked, so auto-fire and taps both land. Non-shoot remotes pass through untouched, and an explicit handled flag keeps the original call from firing twice.
- **Hooks support the rewrite.** `__index` redirects `mouse.Hit` / `Target` / `UnitRay`, `__namecall` redirects `Raycast` / `FindPartOnRay*` / `ScreenPointToRay` / `ViewportPointToRay` to the target; Raycast accepts rays starting within 60 studs of the camera (gun muzzle) or pointing forward of the camera look.
- **Hook bodies are cache-only.** `mouse.Hit` / `Target`, camera position, look vector, target unit vector, target position and LMB state are refreshed once per frame on the script thread. Nothing Roblox-API or print runs inside `__index` / `__namecall`; redirect counters flush to the log from the frame loop. Hook errors fall through to the original call and `hookmetamethod` originals are checked before wrappers go live.
- **Frame step is guarded.** Camera, silent caches and aim assist run in `RenderStepped` (the thread public Rivals scripts use) inside a per-frame `pcall`, so one bad call cannot freeze targeting; errors log at most 5 times. Cam guard snapshots the camera, runs silent aim and compares right away - before aim assist - then shows `cam:fixed` / `cam:moved` plus a move counter in Watermark/Stats.
- **Watermark and stats are on by default (v1.2.1).** Top-left line shows version, esp/aim/silent state, hook state (`hooks:READY` / `hooks:BLOCKED`) and `cam:fixed`. Stats adds `aim:LOCKED` / `on` / `off`, `aim-target`, `aim-mode` (`tp` third person, `fp` first person mouse move, `fp-cam` CFrame fallback when `mousemoverel` is missing), `redirects`, `last` redirect source, rig count, clicks, camera move counter and `mouse-move:yes/no`. These are the fastest way to tell which path a specific executor is taking.
- **ESP** is pure ScreenGui: `render_kit` projection + marker frames (box, health bar, name, distance). No Drawing library needed.
- **Tracer** is `line_kit` (rotated frame + gradient fade). **FOV ring** is a rounded frame with UIStroke.
- **UI scan clicker** walks `PlayerGui` via `scan_kit` (0.15s cache, skips the script's own GUIs) and dispatches with `click_kit` (`firesignal` first, `VirtualUser:ClickButton1` fallback).
- Unload from the executor console: `getgenv().RIVALS_KIT_UNLOAD()`.

## Notes

- Defaults: aim assist ON with Aim key `always`, FOV 180, smoothing 30, max speed 1200, velocity lead 0.12; silent aim ON (auto trigger, FOV 250, velocity lead shared); ESP on; FOV ring on; tracer on; watermark on; stats on.
- If the executor blocks metamethod hooks, silent aim stays idle (watermark shows `hooks:BLOCKED`) but aim assist still runs.
- Aim assist in first person needs `mousemoverel` from the executor (reported in stats as `mouse-move:yes/no` and in the boot log); if missing it falls back to CFrame writes, which Rivals overwrites.
- Trigger bot and cursor aim need `mouse1click` / `mousemoverel` (both off by default).
- Version 1.2.1 - source assembled in `Scripts/rk_part1..4.lua`; UI kit designed by Antigravity.
