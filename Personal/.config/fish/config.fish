source /usr/share/cachyos-fish-config/cachyos-config.fish

# overwrite greeting
# potentially disabling fastfetch
#function fish_greeting
#    # smth smth
#end

set -gx TERMINAL kitty
set -gx EDITOR zeditor

### --- FZF CONFIGURATION --- ###

# 1. Initialize fzf integration (Enables Ctrl+R, Ctrl+T, and Alt+C)
fzf --fish | source

# 2. Make Ctrl+T search your entire HOME directory (all your folders)
# We use 'find ~' so it sees everything you own, regardless of where you are.
# '2>/dev/null' hides "Permission Denied" errors from system folders.
# set -ux FZF_CTRL_T_COMMAND "find ~ -type f 2>/dev/null"

# 3. Make Alt+C (Change Directory) search all folders in HOME
# set -ux FZF_ALT_C_COMMAND "find ~ -type d 2>/dev/null"

# 4. UI Customization (Optional but looks great)
# --height 40%: Don't take up the whole screen
# --layout=reverse: Put the search bar at the top
# --border: Add a nice frame around the finder
set -gx FZF_DEFAULT_OPTS "--height 40% --layout=reverse --border --info=inline"

# 5. Advanced: Using 'fd' for speed
set -gx FZF_CTRL_T_COMMAND "fd --type f --hidden --exclude .git --base-directory ~"
set -gx FZF_ALT_C_COMMAND "fd --type d --hidden --exclude .git --base-directory ~"

### --- END FZF CONFIG --- ###

alias c 'zeditor'
alias cls 'clear && fastfetch'
alias weather 'rustormy -m full -c'
alias youtube 'youtube-tui'

function __pm --argument-names mode
    set -l out (sudo -n /usr/local/bin/powertune $mode 2>&1)
    or begin
        notify-send -u critical powertune "$out"
        return 1
    end
    switch $mode
        case eco;      swayosd-client --custom-message "Icy Mode · 18W"
        case balanced; swayosd-client --custom-message "Balanced · 25W"
        case perf;     swayosd-client --custom-message "committed die · 30W"
    end
end

function __pmmode
    string trim -- (cat /sys/firmware/acpi/platform_profile)
end

set -q __pmmodes; or set -g __pmmodes quiet balanced performance

function __pmstep --argument-names d
    set -l i (contains -i -- (__pmmode) $__pmmodes)
    test -n "$i"; or set i 2
    set -l n (math "min(max($i + $d, 1), 3)")
    if test $n -eq $i
        swayosd-client --custom-message "you're cooked lil bro (at limit)"
        return 0
    end
    switch $__pmmodes[$n]
        case quiet;       __pm eco
        case balanced;    __pm balanced
        case performance; __pm perf
    end
end

function toohot!   ; __pmstep -1 ; end
function overclock ; __pmstep +1 ; end

function powertune
    sudo -n /usr/local/bin/powertune $argv
end

function diskard
    read -l -P "Empty trash? [y/N] " ans
    if test "$ans" = "y"
        rm -rf ~/.local/share/Trash/{files,info}/*
        echo "Trash emptied."
    else
        echo "Canceled."
    end
end

# Mount Windows drive with user permissions & bypass sudden dirty locks
alias mntwin="sudo mkdir -p ~/Network/Windows && sudo mount -t ntfs3 -o uid=(id -u),gid=(id -g),force /dev/nvme0n1p3 ~/Network/Windows"

# Unmount Windows drive safely
alias unmntwin="sudo umount ~/Network/Windows && rmdir ~/Network/Windows"

alias mntdroid='mkdir -p ~/Network/Android && adbfs ~/Network/Android'
alias unmntdroid='fusermount -u ~/Network/Android'

alias dnd="histui dnd toggle"

starship init fish | source

zoxide init fish | source
