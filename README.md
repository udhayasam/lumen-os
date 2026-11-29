# Lumen OS

A lightweight Linux distribution with a Windows-style desktop.

- **Base:** Ubuntu 24.04 LTS (security updates until 2029)
- **Desktop:** XFCE, laid out like Windows 10: bottom taskbar, Start menu with search, pinned apps, open-window buttons, system tray, clock, and a "show desktop" corner
- **Look:** Arc theme, Papirus icons, Noto Sans font, its own logo and wallpaper (no Microsoft assets)
- **Shortcuts:** `Super` Start menu, `Super+E` files, `Super+R` run, `Super+D` desktop, `Super+V` clipboard history, `Super+L` lock, `Ctrl+Shift+Esc` task manager, `Alt+Tab` switch windows, `Print` screenshot
- **Apps:** Files (Thunar), Web browser (GNOME Web), Software Center (Flatpak/Flathub), Terminal, Text editor, Calculator, PDF viewer, Media player (Celluloid), Image viewer, Disks, Bluetooth manager, Night Light, Clipboard manager, Task manager, Archive manager
- **Installer:** Calamares graphical installer, with an "Install Lumen OS" icon on the live desktop
- **Boots on:** BIOS and UEFI (turn off Secure Boot; the boot loader isn't signed)

## Using the ISO

1. Write the ISO to a USB stick with [balenaEtcher](https://etcher.balena.io) or Rufus (use "DD mode" in Rufus), or open it in VirtualBox/VMware.
2. Boot from it and pick **Try or install Lumen OS**. You'll get the live desktop signed in as `lumen`. The password is `live` if anything asks for one.
3. Double-click **Install Lumen OS** on the desktop to install it to disk.

Recommended: 2 GB RAM, 15 GB disk.

## Building it yourself

You need Ubuntu 24.04 (a VM is fine), about 10 GB of free space and an internet connection.

```bash
sudo ./build.sh
```

The ISO appears in `out/`. It takes 20–60 minutes depending on the machine; most of that is compression.

## Making it yours

| What | Where |
|---|---|
| Name and version | top of `build.sh` (`OS_NAME`, `OS_ID`, `OS_VERSION`) |
| Apps included | `packages.list` (one package per line) |
| Logo | `overlay/usr/share/lumen/logo.svg` |
| Wallpaper | `overlay/usr/share/lumen/wallpaper.svg` |
| Taskbar layout | `overlay/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml` |
| Theme, icons, fonts | `.../xsettings.xml` and `.../xfwm4.xml` in the same folder |
| Keyboard shortcuts | `.../xfce4-keyboard-shortcuts.xml` |
| Installer look | `customize.sh`, section "Installer (Calamares) branding" |

To try a change quickly without rebuilding, tweak the desktop in the live session (right-click the taskbar → Panel → Panel Preferences), then copy the files from `~/.config/xfce4/xfconf/xfce-perchannel-xml/` back into the overlay.

## Ideas for next steps

- Run Windows programs: add `wine` and `winetricks` to `packages.list`
- Use Firefox instead of GNOME Web: add Mozilla's apt repository in `customize.sh`
- A boot splash: add `plymouth` and `plymouth-themes`
- Windows 11 look: centre the taskbar items and switch to a rounded theme

## Legal notes

Lumen OS is built from free software (mostly GPL). If you share the ISO, also publish this build kit so others can get the source. Don't add Microsoft's logos, wallpapers, icons or fonts, and don't call it "Windows".
