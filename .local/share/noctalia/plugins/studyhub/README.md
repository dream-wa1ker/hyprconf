# Cards for Noctalia

Markdown cards backed by `/home/rev/Workspace/notes/scratchpad`, configurable in
Noctalia → Plugins → Cards → Cards directory. Existing Markdown files are read
in place. The existing Notes bar button now toggles Cards.

## Use

- Click a card to read it in the compact sidebar; Back returns to the list.
- Expand for a two-pane workspace: note/editor on the left, searchable cards on the right.
- The card index reveals progressively during expansion. Edit or New opens the writing view.
- Edit switches to Markdown source; Preview returns to rendering.
- Edits autosave on the next one-second update, on navigation, and on close.
- Enter in the filename field renames the file; Ctrl+Enter in the editor saves.
- Plus creates a unique Untitled.md. Pin keeps a card at the top.
- Trash moves a file to `.trash` within the notes directory; restore it there manually.
- The header arrow changes between the 500 px list and 1000 px workspace, clamped to screen size.
- Outside-click leaves Cards open. The header X or the bar button closes it.

The sidebar keeps its fixed right edge, flush placement, concave joins, bar-linked
opacity, and Hyprland blur. Search matches filenames and content. The list checks file metadata
once per second while open and outside editing. Unchanged notes reuse cached previews
and search text; the UI redraws only after changes. The selected reader also checks
its contents for external edits. Refresh forces a complete reread. Closed Cards do
not poll the notes directory.

Saves compare the disk contents with the original before replacing a file. If another
app changed it, Cards refuses to overwrite it and preserves the draft in the plugin
data directory, showing its path. Resolve the versions there before continuing.
Saves use a temporary file and rename. Pins are stored in plugin data.

## Commands

```sh
noctalia msg plugin rev/studyhub:controller all toggle
noctalia msg plugin rev/studyhub:controller all expand
noctalia msg plugin rev/studyhub:controller all collapse
noctalia msg plugin rev/studyhub:controller all close
```

The internal plugin ID remains `rev/studyhub` so existing bindings keep working.

## Verification

```sh
noctalia plugins lint ~/.local/share/noctalia/plugins/studyhub
lua ~/.local/share/noctalia/plugins/studyhub/tests/cards.lua
```

The Lua checks use an in-memory filesystem and never write to your notes.

## Reserve space

Enable **Reserve space** in Noctalia Settings → Plugins → Cards. Tiled windows
then leave room for the 500 px sidebar or expanded workspace. Turning it off restores
the overlay behavior. Closing Cards releases the space. The reserved target width
stays constant during each slide so windows do not resize on every animation frame.
Floating windows retain their positions, as with other layer-shell panels.
