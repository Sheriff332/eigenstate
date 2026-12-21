# Eigenstate, reborn
Highly opinionated (and mostly sane) KDE Plasma 6 dotfiles built on **CachyOS**. Use at your own risk.

---

## Dependencies

Install what you actually want to use (Arch / CachyOS):

```bash
# Core theming & rice
sudo pacman -S kde-material-you-colors darkly fish starship fastfetch cava micro
```

> [!NOTE]
> Install Panel Colorizer from Plasma's Get New Widgets / AUR if not bundled


```bash
# Audio / mic stack (optional)
sudo pacman -S easyeffects lsp-plugins-lv2 deepfilternet-ladspa
```
```bash
# Powertune backend (optional — ASUS + AMD Ryzen only)
sudo pacman -S asusctl ryzenadj scx-scheds iw
```
```bash
# Konsave (to import the .knsv bundle)
sudo pacman -S uv
uv tool install konsave
```

---

## 1. Install User Dotfiles (Konsave)

Download the latest `.knsv` from **Releases**, then:

```bash
konsave -i eigenstate.knsv
konsave -a eigenstate
```

Log out and back in so Plasma/KWin reload everything cleanly.

> [!WARNING]
> - **`/home/sheriff` paths:** Some configs/applets (like wallpaper paths in `plasma-org.kde.plasma.desktop-appletsrc`) reference `/home/sheriff`. Update them to your own `$HOME` after importing.
> - **`kwinoutputconfig.json`:** Contains my laptop's display layout, scaling, VRR, and refresh rate. Remove/skip it if your monitor setup breaks or looks weird.
> - **System-wide assets:** Themes, cursors, or fonts installed via `pacman` into `/usr/share/` aren't bundled—install those packages separately.

---

## 2. Optional: Powertune (`system/`)

> [!WARNING]
> `system/powertune` is written for an **ASUS + AMD Ryzen** laptop. Check your Wi-Fi interface (`iw dev`) and dGPU PCI address (`lspci`)—it currently hardcodes `wlan0` and `0000:01:00.0`.

If you're using `power-profiles-daemon` alongside custom `asusctl`/`ryzenadj` limits, mask it if it fights your profiles:
```bash
sudo systemctl mask --now power-profiles-daemon
```

Install the script and sudoers entry (replace `<your-user>` inside `99-powertune.sudoers` first):
```bash
sudo install -Dm755 system/powertune /usr/local/bin/powertune

sed "s/<your-user>/$USER/g" system/99-powertune.sudoers | sudo tee /etc/sudoers.d/99-powertune > /dev/null
sudo chmod 440 /etc/sudoers.d/99-powertune
sudo visudo -cf /etc/sudoers.d/99-powertune
```

> [!NOTE]
> `/usr/local/bin/powertune` must stay owned by `root:root` and mode `755` since it runs via `NOPASSWD:` in sudoers. Its arguments are validated inside the script.

---

## 3. Optional: Keep Laptop Speakers Selectable With Headphones Plugged In

By default, PipeWire's ALSA card profile marks the internal `Speaker` port as unavailable whenever a 3.5mm jack is plugged in.

1. *(If needed)* Open `alsamixer`, press `F6` to select your laptop audio card (`HD-Audio Generic`), set **`Auto-Mute Mode`** to **`Disabled`**, and run `sudo alsactl store`.
2. Patch PipeWire's speaker path and restart audio services:
   ```bash
   sudo sed -i '/\[Jack Headphone\]/,/^$/ s/state.plugged = no/state.plugged = unknown/' /usr/share/alsa-card-profile/mixer/paths/analog-output-speaker.conf
   systemctl --user restart pipewire pipewire-pulse wireplumber
   ```
3. Persist across `alsa-card-profiles` updates with the included pacman hook:
   ```bash
   sudo install -Dm644 system/99-fix-speakers.hook /etc/pacman.d/hooks/99-fix-speakers.hook
   ```

---

## Updating This Repo (For Me)

Run `./sync.sh` to re-save, re-export, and unpack the latest Konsave snapshot into `konsave/`, then review `git diff` before committing/pushing.
