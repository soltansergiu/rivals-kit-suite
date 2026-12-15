# RIVALS KIT :: control deck - v1.0.0

ESP boxes, aim assist, silent aim and a PlayerGui click scanner for **RIVALS** (Roblox). Single-file ScreenGui script, built from the six Antigravity Luau toolkit modules (ui / input / render / line / scan / click) wired into the Rivals targeting engine.

## Load

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/soltansergiu/rivals-kit-suite/main/rivals_kit.lua"))()
```

## In-game menu

Press **Right Shift** to open/close. Dark deck with gradient top rail, three tabs, pill toggles, gradient sliders, dropdowns, drag by the header, `Esc` closes.

- **Visuals** - ESP master, boxes (render-kit markers with health bars), names, distance, health, FOV ring, line-kit tracer, rigs/NPCs, ESP range, chams, fullbright, watermark, stats.
- **Aim** - aim assist, hard lock, fire snap, camera fallback, aim key, aim mode, aim FOV, smoothing, max speed, velocity lead, silent aim, silent wall check, hitbox expander, projectile catch, silent trigger, silent FOV, team check, aim wall check.
- **Extras** - trigger bot, cursor aim, trigger radius, UI scan clicker (button label textbox, auto click, click interval, Scan buttons, Click once).

## How it works

- **ESP** is pure ScreenGui: `render_kit` projection + marker frames (box, health bar, name, distance). No Drawing library needed, works on every executor.
- **Tracer** is `line_kit` (rotated frame + gradient fade). **FOV ring** is a rounded frame with UIStroke.
- **Silent aim** hooks the game metatable (`__index` + `__namecall`) and redirects `mouse.Hit` / `Target` / `UnitRay`, raycasts and shot remotes. Needs an executor with `hookmetamethod` or `getrawmetatable`; if hooks are blocked the camera fallback drives aim instead.
- **UI scan clicker** walks `PlayerGui` via `scan_kit` (0.15s cache, skips the script's own GUIs) and dispatches with `click_kit` (`firesignal` first, `VirtualUser:ClickButton1` fallback).
- Unload from the executor console: `getgenv().RIVALS_KIT_UNLOAD()`.

## Notes

- Defaults: silent aim on (auto trigger), aim assist off, ESP on, FOV ring on, tracer on.
- Trigger bot and cursor aim need `mouse1click` / `mousemoverel` from the executor.
- Version 1.0.0 - source assembled in `Scripts/rk_part1..4.lua`.
