function __fzf_reverse_isearch
    # Give command history more room without resizing other fzf menus.
    set -lx FZF_TMUX_HEIGHT 80%
    history merge
    history -z | eval (__fzfcmd) --read0 --print0 --tiebreak=index --toggle-sort=ctrl-r $FZF_DEFAULT_OPTS $FZF_REVERSE_ISEARCH_OPTS --no-multi-line --no-wrap --height=80% -q '(commandline)' | read -lz result
    and commandline -- $result
    commandline -f repaint
end
