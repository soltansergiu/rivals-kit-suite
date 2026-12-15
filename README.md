# RIVALS KIT :: control deck - v1.2.0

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

- **Aim assist works in first person again.** Rivals keeps ownership of the camera in first person and overwrites `Camera.CFrame` every frame. When the camera sits at the local head (or mouse is center-locked), aim assist now nudges the real mouse toward the target with `mousemoverel` - the same approach public Rivals aimbots use - instead of writing the camera. In third person it still eases the camera with a `CFrame.lookAt` lerp. It runs whenever the aim key is held/toggled, independent of silent aim; pick `always` as Aim key to have it engaged whenever Aim assist is on.
- **Silent aim rewrites shoot remotes bluntly.** An `__namecall` hook matches `FireServer` / `InvokeServer` on remotes whose name contains shoot / fire / bullet / gun / shot / damage / attack / swing / throw / melee / cast (plus known names like `Shoot`, `UseItem`, `FireWeapon`) and replaces every `Vector3` argument with the predicted target head position, every `CFrame` with `CFrame.new(target)` and every `Ray` origin with `target`. No trigger gate: it rewrites whenever a target is locked, so auto-fire and taps both land. Non-shoot remotes pass through untouched, and an explicit handled flag keeps the original call from firing twice.
- **Hooks support the rewrite.** `__index` redirects `mouse.Hit` / `Target` / `UnitRay`, `__namecall` redirects `Raycast` / `FindPartOnRay*` / `ScreenPointToRay` / `ViewportPointToRay` to the target; Raycast accepts rays starting within 60 studs of the camera (gun muzzle) or pointing forward of the camera look.
- **Hook bodies are cache-only.** `mouse.Hit` / `Target`, camera position, look vector, target unit vector, target position and LMB state are refreshed once per frame on the script thread. Nothing Roblox-API or print runs inside `__index` / `__namecall`; redirect counters flush to the log from the frame loop. Hook errors fall through to the original call and `hookmetamethod` originals are checked before wrappers go live.
- **Frame step is guarded.** Camera, silent caches and aim assist run in `RenderStepped` (the thread public Rivals scripts use) inside a per-frame `pcall`, so one bad call cannot freeze targeting; errors log at most 5 times. Cam guard snapshots the camera, runs silent aim and compares right away - before aim assist - then shows `cam:fixed` / `cam:moved` plus a move counter in Watermark/Stats.
- **ESP** is pure ScreenGui: `render_kit` projection + marker frames (box, health bar, name, distance). No Drawing library needed.
- **Tracer** is `line_kit` (rotated frame + gradient fade). **FOV ring** is a rounded frame with UIStroke.
- **UI scan clicker** walks `PlayerGui` via `scan_kit` (0.15s cache, skips the script's own GUIs) and dispatches with `click_kit` (`firesignal` first, `VirtualUser:ClickButton1` fallback).
- Unload from the executor console: `getgenv().RIVALS_KIT_UNLOAD()`.

## Notes

- Defaults: silent aim on (auto trigger), aim assist off (Aim key `rmb`, hold), ESP on, FOV ring on, tracer on.
- If the executor blocks metamethod hooks, silent aim stays idle and the camera stays untouched.
- Aim assist in first person needs `mousemoverel` from the executor (reported in the boot log as `mouse-move yes/no`).
- Trigger bot and cursor aim need `mouse1click` / `mousemoverel` (both off by default).
- Version 1.2.0 - source assembled in `Scripts/rk_part1..4.lua`; UI kit designed by Antigravity.
