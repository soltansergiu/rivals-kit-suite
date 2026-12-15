# RIVALS KIT :: control deck - v1.1.1

ESP boxes, aim assist, silent aim and a PlayerGui click scanner for **RIVALS** (Roblox). Single-file ScreenGui script, built from the Antigravity Luau toolkit modules (ui / input / render / line / scan / click + redirect_kit / cam_guard) wired into the Rivals targeting engine.

## Load

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/soltansergiu/rivals-kit-suite/main/rivals_kit.lua"))()
```

## In-game menu

Press **Right Shift** to open/close. Dark deck with gradient top rail, three tabs, pill toggles, gradient sliders, dropdowns, drag by the header, `Esc` closes.

- **Visuals** - ESP master, boxes (render-kit markers with health bars), names, distance, health, FOV ring, line-kit tracer, rigs/NPCs, ESP range, chams, fullbright, watermark, stats.
- **Aim** - aim assist, aim key, aim mode, aim FOV, smoothing, max speed, velocity lead, silent aim, silent wall check, hitbox expander, projectile catch, silent trigger, silent FOV, team check, aim wall check.
- **Extras** - trigger bot, cursor aim, trigger radius, UI scan clicker (button label textbox, auto click, click interval, Scan buttons, Click once).

## How it works

- **Silent aim never writes the camera.** Bullets and shots are bent by hooks only: `__index` redirects `mouse.Hit` / `Target` / `UnitRay`, `__namecall` redirects raycasts and shot remotes. The camera and crosshair stay exactly where you put them.
- **Aim assist is the only camera writer**, and it is opt-in (default off) - toggle it and hold the aim key (default RMB, hold mode) to ease the camera onto the nearest target in Aim FOV. It runs independently: silent aim being ON no longer defers it into a dead branch.
- **Hook bodies are cache-only.** `mouse.Hit` / `Target`, camera position, look vector, target unit vector and LMB state are refreshed once per frame on the script thread. Nothing Roblox-API or print runs inside `__index` / `__namecall`; redirect counters are flushed to the log from the frame loop. Hook errors fall through to the original call, and `hookmetamethod` originals are checked before wrappers go live.
- **Raycast redirect** accepts rays from the gun muzzle (within 16 studs of the camera) or anything aimed within ~20 degrees of the camera look, covering Rivals' weapon raycasts.
- **Remotes are sent once** - an explicit handled flag stops the original unmodified shot from firing a second time.
- **ESP** is pure ScreenGui: `render_kit` projection + marker frames (box, health bar, name, distance). No Drawing library needed.
- **Tracer** is `line_kit` (rotated frame + gradient fade). **FOV ring** is a rounded frame with UIStroke.
- **Cam guard**: the frame step snapshots the camera, runs silent aim, and compares right away - before opt-in aim assist - then shows `cam:fixed` / `cam:moved` plus a move counter in Watermark/Stats.
- **UI scan clicker** walks `PlayerGui` via `scan_kit` (0.15s cache, skips the script's own GUIs) and dispatches with `click_kit` (`firesignal` first, `VirtualUser:ClickButton1` fallback).
- Unload from the executor console: `getgenv().RIVALS_KIT_UNLOAD()`.

## Notes

- Defaults: silent aim on (auto trigger), aim assist off, ESP on, FOV ring on, tracer on.
- If the executor blocks metamethod hooks, silent aim stays idle and the camera stays untouched.
- Trigger bot and cursor aim need `mouse1click` / `mousemoverel` from the executor (both off by default).
- Version 1.1.1 - source assembled in `Scripts/rk_part1..4.lua`.
