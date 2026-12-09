Collection of highly opinionated and potentially cursed dotfiles, built for CachyOS+Hyprland

Use at your own risk.

https://github.com/user-attachments/assets/869d2c5d-2a53-41b0-8cfd-757e0ec34b45

# For Powertune:

**Critical:** `sudo systemctl mask --now power-profiles-daemon`. Every mainstream DE pulls it in and it writes `platform_profile`, which rewrites the firmware CPU/GPU tables underneath you.

## File locations

```
/usr/local/bin/powertune                          755 root:root
/etc/systemd/system/powertune-boot.service        644
/etc/systemd/system/powertune-power.service       644
/etc/udev/rules.d/99-powertune.rules              644
/etc/sudoers.d/99-powertune                       440 root:root
~/.config/fish/config.fish                        fish functions
/etc/asusd/asusd.ron                              two booleans (see notes)
```

### `/usr/local/bin/powertune`

```bash
#!/usr/bin/env bash
# Single writer for platform profile + SMU limits.
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "powertune: needs root, run with sudo" >&2; exit 1; }

STATE=/run/powertune/mode

# mode  profile   fast  slow  stapm tctl
TABLE='
eco      Quiet        22000 18000 18000 78
balanced Balanced     32000 25000 25000 82
perf     Performance  45000 30000 30000 84
'
row(){ awk -v m="$1" '$1==m' <<<"$TABLE"; }

apply(){
  local m=$1 profile fast slow stapm tctl
  read -r _ profile fast slow stapm tctl < <(row "$m")
  [ -n "${profile:-}" ] || { echo "unknown mode: $m" >&2; exit 2; }

  asusctl profile set "$profile"      # active
  asusctl profile set -a "$profile"   # AC target
  asusctl profile set -b "$profile"   # battery target

  ryzenadj --fast-limit="$fast" --slow-limit="$slow" \
           --stapm-limit="$stapm" --slow-time=5 --tctl-temp="$tctl" >/dev/null

  mkdir -p "${STATE%/*}"; printf '%s\n' "$m" > "$STATE"
  echo "$m: $profile, ${fast%000}W burst / ${slow%000}W sustained, tctl ${tctl}C"
}

verify(){
  asusctl profile get
  printf 'acpi:   %s\n' "$(cat /sys/firmware/acpi/platform_profile)"
  printf 'boost:  %s\n' "$(cat /sys/devices/system/cpu/cpufreq/boost)"
  if [ "$(id -u)" -eq 0 ]; then
    ryzenadj -i | grep -Ei 'PPT LIMIT (FAST|SLOW)|PPT VALUE SLOW|THM (LIMIT|VALUE) CORE'
  else
    echo "PPT table needs root — re-run with sudo" >&2
  fi
}

case "${1:-}" in
  eco|balanced|perf) apply "$1" ;;
  --reapply) apply "$(cat "$STATE" 2>/dev/null || echo eco)" ;;
  --verify)  verify ;;
  *) echo "usage: powertune {eco|balanced|perf|--reapply|--verify}" >&2; exit 2 ;;
esac
```

### `/etc/systemd/system/powertune-boot.service`

```ini
[Unit]
Description=Apply declared CPU power limits
After=asusd.service suspend.target hibernate.target
Wants=asusd.service

[Service]
Type=oneshot
ExecStartPre=/bin/sleep 1
ExecStart=/usr/local/bin/powertune --reapply

[Install]
WantedBy=multi-user.target suspend.target hibernate.target
```

### `/etc/systemd/system/powertune-power.service`

```ini
[Unit]
Description=Re-assert CPU power limits after AC change

[Service]
Type=oneshot
ExecStartPre=/bin/sleep 2
ExecStart=/usr/local/bin/powertune --reapply
```

### `/etc/udev/rules.d/99-powertune.rules`

```
SUBSYSTEM=="power_supply", ATTR{type}=="Mains", ACTION=="change", TAG+="systemd", ENV{SYSTEMD_WANTS}+="powertune-power.service"
```

### `/etc/sudoers.d/99-powertune`

```
YOURUSER ALL=(root) NOPASSWD: /usr/local/bin/powertune
```

No arguments specified deliberately — that allows any args, and the script whitelists them itself.

### `~/.config/fish/config.fish`

```fish
function powertune
    sudo -n /usr/local/bin/powertune $argv
end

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
```

## Install sequence

```bash
sudo loginctl 2>/dev/null; systemctl mask --now power-profiles-daemon

sudo install -Dm755 powertune /usr/local/bin/powertune
sudo install -Dm644 powertune-boot.service  /etc/systemd/system/
sudo install -Dm644 powertune-power.service /etc/systemd/system/
sudo install -Dm644 99-powertune.rules      /etc/udev/rules.d/

sudo sh -c 'echo "YOURUSER ALL=(root) NOPASSWD: /usr/local/bin/powertune" > /etc/sudoers.d/99-powertune'
sudo chmod 440 /etc/sudoers.d/99-powertune && sudo visudo -c

sudo systemctl daemon-reload
sudo systemctl enable powertune-boot.service
sudo udevadm control --reload-rules
sudo udevadm trigger --subsystem-match=power_supply
```

/etc/asusd/asusd.ron: set change_platform_profile_on_battery: false and change_platform_profile_on_ac: false. It doesn't save the limits (the EC writes those regardless) but it stops the profile name itself moving under you.


### Keep Laptop Speakers Available When Headphones Are Plugged In

By default, PipeWire's ALSA card profile marks the internal `Speaker` port as unavailable whenever a 3.5mm jack is plugged in.

1. *(If needed)* Ensure hardware auto-mute is disabled:
   Open `alsamixer`, press `F6` to pick your laptop audio card (`HD-Audio Generic`), set **`Auto-Mute Mode`** to **`Disabled`**, and run `sudo alsactl store`.

2. Patch PipeWire's speaker path so it ignores the headphone jack state and restart audio services:
   ```bash
   sudo sed -i '/\[Jack Headphone\]/,/^$/ s/state.plugged = no/state.plugged = unknown/' /usr/share/alsa-card-profile/mixer/paths/analog-output-speaker.conf
   systemctl --user restart pipewire pipewire-pulse wireplumber
   ```

3. Persist across `alsa-card-profiles` package updates with a `pacman` hook:
   ```bash
   sudo mkdir -p /etc/pacman.d/hooks
   sudo tee /etc/pacman.d/hooks/99-fix-speakers.hook > /dev/null << 'EOF'
   [Trigger]
   Operation = Install
   Operation = Upgrade
   Type = Package
   Target = alsa-card-profiles

   [Action]
   Description = Keeping laptop speakers selectable while headphones are plugged in...
   When = PostTransaction
   Exec = /usr/bin/sed -i '/\[Jack Headphone\]/,/^$/ s/state.plugged = no/state.plugged = unknown/' /usr/share/alsa-card-profile/mixer/paths/analog-output-speaker.conf
   EOF
   ```
