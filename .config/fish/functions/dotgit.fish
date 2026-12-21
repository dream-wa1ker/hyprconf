function dotgit --description 'Manage my dotfiles with Git'
    command git --git-dir="$HOME/.local/state/dotfiles" --work-tree="$HOME" $argv
end
