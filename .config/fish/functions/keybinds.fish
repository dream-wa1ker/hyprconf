# Search live Hyprland shortcuts. Enter copies; Escape closes.
# Usage: keybinds [--list | --search TEXT]
function __keybinds_error --argument-names message
    printf 'keybinds: %s\n' "$message" >&2
    if command -q notify-send
        command notify-send 'Shortcut viewer' "$message"
    end
    return 1
end

function keybinds --description 'Search and copy live Hyprland shortcuts'
    set -l list_only false
    set -l query ''
    switch "$argv[1]"
        case --list
            if test (count $argv) -ne 1
                printf 'Usage: keybinds [--list | --search TEXT]\n' >&2
                return 2
            end
            set list_only true
        case --search
            if test (count $argv) -ne 2
                printf 'Usage: keybinds [--list | --search TEXT]\n' >&2
                return 2
            end
            set query "$argv[2]"
        case --help -h
            printf '%s\n' 'Usage: keybinds [--list | --search TEXT]' \
                'Without options: open fuzzel. --list prints the current shortcuts.'
            return 0
        case ''
            if test (count $argv) -gt 0
                printf 'Usage: keybinds [--list | --search TEXT]\n' >&2
                return 2
            end
        case '*'
            printf 'Usage: keybinds [--list | --search TEXT]\n' >&2
            return 2
    end

    set -l dependencies hyprctl jq
    if test "$list_only" = false
        set -a dependencies fuzzel wl-copy
    end
    for dependency in $dependencies
        if not command -q "$dependency"
            __keybinds_error "Missing dependency: $dependency"
            return 1
        end
    end
    set -l bindings (command hyprctl -j binds)
    if test $status -ne 0
        __keybinds_error 'Could not read bindings from Hyprland.'
        return 1
    end
    # Resolve keys from the compositor, including placement submap entry keys.
    set -l rows (printf '%s\n' $bindings | command jq -r '
    def clean: tostring | gsub("[\\u0000-\\u001f\\u007f]"; " ");
    def bit($n): ((. / $n | floor) % 2) == 1;
    def keyname:
        if . == "Return" then "Enter"
        elif . == "space" or . == "Space" then "Space"
        elif . == "Escape" then "Esc"
        elif . == "BackSpace" then "Backspace"
        elif . == "mouse:272" then "Mouse Left"
        elif . == "mouse:273" then "Mouse Right"
        elif . == "mouse:274" then "Mouse Middle"
        elif . == "mouse_up" then "Wheel Up"
        elif . == "mouse_down" then "Wheel Down"
        elif . == "mouse_left" then "Wheel Left"
        elif . == "mouse_right" then "Wheel Right"
        elif length == 1 then ascii_upcase
        else . end;
    def shortcut:
        (.modmask // 0) as $m |
        ([if $m | bit(64) then "Super" else empty end,
          if $m | bit(4) then "Ctrl" else empty end,
          if $m | bit(8) then "Alt" else empty end,
          if $m | bit(1) then "Shift" else empty end,
          if $m | bit(2) then "CapsLock" else empty end,
          if $m | bit(16) then "Mod2" else empty end,
          if $m | bit(32) then "Mod3" else empty end,
          if $m | bit(128) then "Mod5" else empty end,
          (if (.key // "") != "" then .key | keyname
           else "code:" + ((.keycode // 0) | tostring) end)] | join(" + "));
    if type != "array" then error("expected a binding array") else . end |
    . as $all |
    ([$all[] | select((.submap // "") == "" or .submap == "reset") |
       select(.description == "Enter Window Placement Mode") | shortcut] | unique) as $geometry_entries |
    [ .[] | select(.catch_all != true and .enabled != false) |
      (.submap // "") as $scope |
      {shortcut: (
          if $scope == "" or $scope == "reset" then shortcut
          elif $scope == "geometry" and ($geometry_entries | length) > 0 then
              ($geometry_entries | join(" / ")) + " → " + shortcut
          else "[" + $scope + "] " + shortcut end),
       description: (
          if (.description // "") != "" then .description
          elif (.dispatcher // "") | startswith("function:") then "Lua action"
          else (.dispatcher // "Undescribed action") end |
          if $scope == "geometry" then gsub("_"; " ") else . end),
       flags: ([if .release then "release" else empty end,
                if .repeat then "hold to repeat" else empty end,
                if .longPress then "long press" else empty end,
                if .mouse then "drag" else empty end,
                if .locked then "works when locked" else empty end] | join(", "))
      } |
      .shortcut |= clean | .description |= clean
    ] | unique_by([.shortcut, .description, .flags]) |
    sort_by([(.description | ascii_downcase), .shortcut]) |
    .[] | [.shortcut, (.description + if .flags == "" then "" else " [" + .flags + "]" end)] | @tsv
')
    if test $status -ne 0
        __keybinds_error 'Could not decode Hyprland bindings.'
        return 1
    end
    if test (count $rows) -eq 0
        __keybinds_error 'No shortcuts are registered.'
        return 1
    end

    set -l shortcuts
    set -l descriptions
    set -l menu
    set -l width 0
    for row in $rows
        set -l fields (string split -m 1 \t -- "$row")
        set -a shortcuts "$fields[1]"
        set -a descriptions "$fields[2]"
        set -l length (string length -- "$fields[1]")
        if test "$length" -gt "$width"
            set width "$length"
        end
    end
    for i in (seq (count $shortcuts))
        set -a menu (printf '%-*s  %s' "$width" "$shortcuts[$i]" "$descriptions[$i]")
    end
    if test "$list_only" = true
        printf '%s\n' $menu
        return 0
    end

    set -l selected (printf '%s\n' $menu | command fuzzel --dmenu --index --only-match \
        --match-mode=fzf --no-icons --counter --override=main.font=monospace \
        --lines=15 --width=110 --prompt='Shortcuts > ' \
        --placeholder='Search an action or key · Enter copies · Esc closes' \
        --search="$query")
    set -l menu_status $status
    switch "$menu_status"
        case 0
        case 1 2
            return 0 # Fuzzel cancellation.
        case '*'
            __keybinds_error "Fuzzel exited with status $menu_status."
            return 1
    end
    if test (count $selected) -ne 1; or not string match -rq '^[0-9]+$' -- "$selected"
        __keybinds_error 'Fuzzel returned an invalid selection.'
        return 1
    end
    if not test "$selected" -ge 0; or not test "$selected" -lt (count $shortcuts)
        __keybinds_error 'Fuzzel returned an out-of-range selection.'
        return 1
    end
    # Fuzzel uses zero-based indices; Fish lists start at one.
    set -l index (math "$selected + 1")
    if not printf '%s' "$shortcuts[$index]" | command wl-copy
        __keybinds_error 'Could not copy the shortcut.'
        return 1
    end
end
