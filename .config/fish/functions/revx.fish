function revx --description "Manage encrypted Private vault"

    set -l cipher "$HOME/.local/share/private-encrypted"
    set -l mount "$HOME/Private"
    set -l vault "$mount/perception"

    switch "$argv[1]"
        case unlock
            if mountpoint -q -- "$mount"
                echo "[revx] Vault already unlocked."
                return 0
            end

            if not test -f "$cipher/gocryptfs.conf"
                echo "[revx] Error: encrypted storage not initialized." >&2
                return 1
            end

            echo "[revx] Unlocking vault..."

            if not gocryptfs \
                    -idle 2m \
                    -extpass "zenity --password --title=RevX" \
                    "$cipher" "$mount"
                echo "[revx] Unlock failed." >&2
                return 1
            end

            echo "[revx] Vault unlocked."

        case lock
            if not mountpoint -q -- "$mount"
                echo "[revx] Vault already locked."
                return 0
            end

            if fusermount3 -u "$mount"
                echo "[revx] Vault locked."
            else
                echo "[revx] Vault busy. Close applications using it." >&2
                echo "[revx] Processes using vault:"
                fuser -vm "$mount" 2>&1
                return 1
            end

        case perception
            if not mountpoint -q -- "$mount"
                revx unlock
                or return 1
            end

            if not test -d "$vault"
                echo "[revx] Obsidian vault not found: $vault" >&2
                return 1
            end

            echo "[revx] Opening Perception..."
            xdg-open 'obsidian://open?vault=perception'

        case '*'
            echo "Usage: revx <unlock|lock|perception>"
            return 2
    end
end
