# tuios holds a child agent to the mode on its parent's command line and ignores
# settings.json defaultMode (AYEAYE-208), so name that mode on the command line.
# shortcut: reads user settings only, not project/local overrides; drop once tuios reads defaultMode.
function claude --wraps claude
    set -l mode
    if not string match -qr -- '^--(permission-mode|dangerously-skip-permissions)' $argv
        set mode (jq -r '.permissions.defaultMode // empty' ~/.claude/settings.json 2>/dev/null)
    end
    if test -n "$mode"
        command claude --permission-mode $mode $argv
    else
        command claude $argv
    end
end
