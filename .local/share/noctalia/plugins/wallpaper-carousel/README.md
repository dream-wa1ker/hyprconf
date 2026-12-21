# Wallpaper Carousel

Super+W opens a full-width bottom drawer with upward concave corners and bar-matched
transparency/blur. It uses the wallpaper directory from your existing picker:
`/home/rev/Pictures/Wallpapers/nord`. Change it in the plugin settings if needed.

## Browsing

- The center image is the selection; click adjacent previews or the arrows to navigate.
- Search matches names and filenames. Favorites filter is separate from favoriting
  the selected image (heart beside the palette).
- Click a palette swatch to copy its hex code.
- Shuffle changes the selection, without applying it.
- Apply changes only this display by default; toggle This display / All displays first
  to choose the scope. Applying uses Noctalia's normal wallpaper/theme pipeline.
- Left/Up and Right/Down navigate; held arrows repeat. Enter applies. Escape closes.
  A Hyprland submap exists only while the drawer is open and resets on close/unload.
- The gear opens plugin settings. Preview on choose is off by default. When enabled,
  settled selections preview instantly on a temporary background surface; Apply
  commits through Noctalia, and closing simply removes the preview. Preview never
  changes wallpaper settings or runs wallpaper transition effects. The separate
  Preview wallpaper scheme setting optionally generates and applies colors after
  selection settles. It is off by default. Closing restores the original palette
  source and custom-palette preference. Apply returns to that source, which derives
  colors from the committed wallpaper when it is set to Wallpaper.
- The palette selector includes wallpaper generators, built-in palettes, locally cached
  community palettes and custom palettes. Dark/Light toggles Noctalia's global mode.
- Close with X or Super+W. The old picker remains installed and can be opened with
  `noctalia msg panel-toggle ashur-d/wallpaper-widget:hub`.

Super+Alt+W still opens the built-in picker. Existing Wallhaven and video wallpaper
shortcuts are preserved. Super+A and the Cards plugin are unchanged.

The drawer is 520 screen pixels tall, clamped on short outputs, and opens in 280 ms.
Navigation interpolates image positions and sizes over 220 ms, preserving motion
when navigation repeats. Previews wait for that transition to settle. Source wallpaper files are never modified.
Thumbnails and image metadata are cached in the plugin data directory, invalidated
by source path, timestamp and file size. Favorite metadata is stored there too.

Scanning includes subdirectories and skips hidden folders. Invalid image files are
reported as skipped. ImageMagick and Python 3 are the only extra tools used, and
both were already installed. Initial scan can take longer than later cache reads.

## Commands and checks

```sh
noctalia msg plugin rev/wallpaper-carousel:controller all toggle
noctalia msg plugin rev/wallpaper-carousel:drawer all next
noctalia msg plugin rev/wallpaper-carousel:drawer all previous
noctalia msg plugin rev/wallpaper-carousel:drawer all favorite
noctalia msg plugin rev/wallpaper-carousel:drawer all apply
noctalia plugins lint ~/.local/share/noctalia/plugins/wallpaper-carousel
lua ~/.local/share/noctalia/plugins/wallpaper-carousel/tests/model.lua
```

The model test uses mocks and does not apply real wallpapers. Live validation covers
loading the 12 existing images, drawer geometry, navigation and close/reopen behavior.

Preview/keyboard regression check:
`lua ~/.local/share/noctalia/plugins/wallpaper-carousel/tests/controller.lua`

Scheme generation is serialized; superseded selections cannot apply late colors.
Noctalia's normal app-theme templates follow scheme previews too. A private generated
custom palette is used during preview and excluded from this carousel's palette list.
Regression check: `lua ~/.local/share/noctalia/plugins/wallpaper-carousel/tests/scheme.lua`.

The palette button opens a searchable, scrollable in-drawer dropdown. Click it
again to dismiss; selecting a palette applies it and closes the menu.
The dropdown overlays the filmstrip; images remain visible and keep their positions.

The carousel does not modify the left bar’s visibility or smart-hide behavior.

## Minimal mode

Enable **Minimal** in Noctalia Settings → Plugins → Wallpaper Carousel.
Only the wallpaper filmstrip, image names and palette swatches are shown. Search,
palette picker, theme toggle, metadata, action buttons and status text are omitted.
Arrow keys navigate, Enter applies and Escape/Super+W close. Clicking a neighboring
wallpaper selects it. Existing wallpaper/scheme preview settings still apply.
Disable Minimal from the same plugin settings to bring the full controls back.

Adjacent previews are approximately 74% of the center width. More distant previews
shrink and fade progressively toward the carousel ends, including during navigation.
