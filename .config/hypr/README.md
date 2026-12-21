# Desktop configuration

Edit the live files directly. This setup has no saved desktop profiles or chezmoi integration.

- `hyprland/keybinds.lua`: shortcuts, actions and shortcut options.
- `hyprland/variables.lua`: applications, primary terminal, geometry and shared settings.
- `hyprland/*.lua`: compositor behavior; `hyprland/lib/` contains internal helpers.
- `~/.config/fish/functions/keybinds.fish`: live shortcut viewer, opened with Super+K or `keybinds` in Fish.
- `noctalia.lua`: generated palette; Noctalia owns this file.

Noctalia retains its current wallpaper, colors, widgets and template selections in
`~/.local/state/noctalia/settings.toml`, with overrides/templates in `~/.config/noctalia/`.
Changing the wallpaper still regenerates enabled application themes automatically.
Super+Alt+Space is free; the desktop profile switcher has been removed.

Offline checks: run `lua ~/.config/hypr/tests/<name>.lua`.

Hold Super+Shift+Arrow to move floating windows by `floatingMoveStep` pixels per
repeat (default 20, in `hyprland/variables.lua`). Tiled windows keep directional
layout movement. Super+Z opens the existing placement/snap controls.
