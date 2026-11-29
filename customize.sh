#!/usr/bin/env bash
# Runs inside the chroot. Applies branding, defaults and installer tweaks.
set -euo pipefail
: "${OS_NAME:=Lumen OS}" "${OS_ID:=lumen}" "${OS_VERSION:=1.0}"

# ---- Locale
sed -i 's/^# *en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen 2>/dev/null || echo 'en_US.UTF-8 UTF-8' >> /etc/locale.gen
locale-gen >/dev/null
echo 'LANG=en_US.UTF-8' > /etc/default/locale

# ---- OS identity (diverted so Ubuntu updates don't overwrite it)
dpkg-divert --quiet --local --no-rename --add /usr/lib/os-release
cat > /usr/lib/os-release <<EOF
PRETTY_NAME="$OS_NAME $OS_VERSION"
NAME="$OS_NAME"
VERSION_ID="$OS_VERSION"
VERSION="$OS_VERSION"
VERSION_CODENAME=noble
ID=$OS_ID
ID_LIKE="ubuntu debian"
UBUNTU_CODENAME=noble
HOME_URL="https://github.com/"
LOGO=lumen-logo
EOF
ln -sf ../usr/lib/os-release /etc/os-release
echo "${OS_ID}-os" > /etc/hostname
cat > /etc/lsb-release <<EOF
DISTRIB_ID=Lumen
DISTRIB_RELEASE=$OS_VERSION
DISTRIB_CODENAME=noble
DISTRIB_DESCRIPTION="$OS_NAME $OS_VERSION"
EOF
# Terminal login message: drop Ubuntu's help links
chmod -x /etc/update-motd.d/10-help-text /etc/update-motd.d/50-motd-news 2>/dev/null || true
cat > /etc/issue <<EOF
$OS_NAME $OS_VERSION \\n \\l

EOF

# ---- Logo as an icon everywhere
for s in 48 64 128 256 scalable; do
  if [ "$s" = scalable ]; then d=/usr/share/icons/hicolor/scalable/apps; else d=/usr/share/icons/hicolor/${s}x${s}/apps; fi
  mkdir -p "$d"; [ "$s" = scalable ] && cp /usr/share/lumen/logo.svg "$d/lumen-logo.svg"
done
gtk-update-icon-cache -q /usr/share/icons/hicolor 2>/dev/null || true

# ---- Wallpaper: replace XFCE's default backdrop with ours
f=/usr/share/backgrounds/xfce/xfce-shapes.svg
dpkg-divert --quiet --local --rename --add "$f"
cp /usr/share/lumen/wallpaper.svg "$f"

# ---- Pinned taskbar apps (Files, Browser, Terminal)
P=/etc/skel/.config/xfce4/panel
mkdir -p $P/launcher-9 $P/launcher-10 $P/launcher-11
cp /usr/share/applications/thunar.desktop                $P/launcher-9/thunar.desktop
cp /usr/share/applications/org.gnome.Epiphany.desktop    $P/launcher-10/browser.desktop
cp /usr/share/applications/xfce4-terminal.desktop        $P/launcher-11/terminal.desktop

# ---- Default browser
mkdir -p /etc/xdg/xfce4
cat > /etc/xdg/xfce4/helpers.rc <<EOF
WebBrowser=epiphany
FileManager=thunar
TerminalEmulator=xfce4-terminal
EOF
xdg-mime default org.gnome.Epiphany.desktop x-scheme-handler/http x-scheme-handler/https text/html 2>/dev/null || true
xdg-mime default atril.desktop application/pdf 2>/dev/null || true

# ---- Bluetooth service
systemctl enable bluetooth 2>/dev/null || true

# ---- Flatpak / Flathub repository (for Software Center)
if command -v flatpak >/dev/null; then
  flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo 2>/dev/null || true
fi

# ---- Polkit agent so "enter password" dialogs work
cat > /etc/xdg/autostart/lumen-polkit.desktop <<EOF
[Desktop Entry]
Type=Application
Name=Authentication Agent
Exec=lxpolkit
OnlyShowIn=XFCE;
NoDisplay=true
EOF

# ---- Login screen
mkdir -p /etc/lightdm/lightdm.conf.d
cat > /etc/lightdm/lightdm-gtk-greeter.conf <<EOF
[greeter]
background=/usr/share/lumen/wallpaper.svg
theme-name=Arc-Dark
icon-theme-name=Papirus
font-name=Noto Sans 11
default-user-image=/usr/share/lumen/logo.svg
indicators=~host;~spacer;~clock;~spacer;~session;~a11y;~power
clock-format=%H:%M   %a %d %b
EOF
cat > /etc/lightdm/lightdm.conf.d/50-lumen.conf <<EOF
[Seat:*]
greeter-session=lightdm-gtk-greeter
user-session=xfce
EOF

# ---- Installer (Calamares) branding + Ubuntu fixes
if [ -d /etc/calamares ]; then
  B=/etc/calamares/branding/lumen
  mkdir -p "$B"
  cp /usr/share/lumen/logo.svg "$B/logo.svg"
  # Calamares wants raster images; render the SVG if rsvg is around, else reuse Debian's
  if command -v rsvg-convert >/dev/null; then
    rsvg-convert -w 256 -h 256 /usr/share/lumen/logo.svg -o "$B/logo.png"
  else
    cp /etc/calamares/branding/debian/logo.png "$B/logo.png" 2>/dev/null || true
  fi
  cp /etc/calamares/branding/debian/show.qml "$B/show.qml" 2>/dev/null || cat > "$B/show.qml" <<'EOF'
import QtQuick 2.0
import calamares.slideshow 1.0
Presentation { id: presentation
  Slide { Text { anchors.centerIn: parent; text: "Installing Lumen OS..."; font.pixelSize: 22; color: "#ffffff" } }
}
EOF
  # Debian's slideshow references images we don't ship; replace with a simple slide
  cat > "$B/show.qml" <<'EOF'
import QtQuick 2.0
import calamares.slideshow 1.0
Presentation {
  id: presentation
  Timer { interval: 8000; running: presentation.activatedInCalamares; repeat: true; onTriggered: presentation.goToNextSlide() }
  Slide {
    Rectangle { anchors.fill: parent; color: "#14407a" }
    Image { source: "logo.png"; width: 128; height: 128; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.22 }
    Text { text: "Welcome to Lumen OS"; color: "white"; font.pixelSize: 26; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.6 }
    Text { text: "Lightweight. Familiar. Yours."; color: "#bfe9ff"; font.pixelSize: 16; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.6 + 40 }
  }
}
EOF
  cat > "$B/branding.desc" <<EOF
---
componentName:  lumen
welcomeStyleCalamares: false
welcomeExpandingLogo: true
windowExpanding: normal
windowSize: 900px,620px
windowPlacement: center
sidebar: widget
navigation: widget
strings:
    productName:         "$OS_NAME"
    shortProductName:    "$OS_NAME"
    version:             "$OS_VERSION"
    shortVersion:        "$OS_VERSION"
    versionedName:       "$OS_NAME $OS_VERSION"
    shortVersionedName:  "$OS_NAME $OS_VERSION"
    bootloaderEntryName: "$OS_NAME"
    productUrl:          ""
    supportUrl:          ""
    knownIssuesUrl:      ""
    releaseNotesUrl:     ""
images:
    productLogo:         "logo.png"
    productIcon:         "logo.png"
    productWelcome:      "logo.png"
slideshow:               "show.qml"
slideshowAPI:            2
style:
   SidebarBackground:        "#1c1f26"
   SidebarText:              "#ffffff"
   SidebarTextCurrent:       "#5ee7df"
   SidebarBackgroundCurrent: "#2a2f3a"
EOF
  sed -i 's/^branding:.*/branding: lumen/' /etc/calamares/settings.conf
fi

# ---- Installer helper scripts: the Debian ones point at Debian servers, use Ubuntu's
cat > /usr/sbin/sources-media <<'XEOF'
#!/bin/sh
# Lumen OS: there is no package pool on the live medium, nothing to mount
exit 0
XEOF
cat > /usr/sbin/sources-final <<'XEOF'
#!/bin/sh
CHROOT=$(mount | grep proc | grep calamares | awk '{print $3}' | sed -e "s#/proc##g")
cat > $CHROOT/etc/apt/sources.list <<YEOF
deb http://archive.ubuntu.com/ubuntu noble main restricted universe multiverse
deb http://archive.ubuntu.com/ubuntu noble-updates main restricted universe multiverse
deb http://security.ubuntu.com/ubuntu noble-security main restricted universe multiverse
YEOF
exit 0
XEOF
cat > /usr/sbin/bootloader-config <<'XEOF'
#!/bin/bash
# Lumen OS: GRUB tools are already in the image. With internet, also add the full
# grub package so the bootloader gets updates; never fail the install without it.
CHROOT=$(mount | grep proc | grep calamares | awk '{print $3}' | sed -e "s#/proc##g")
if [ "$(mount | grep $CHROOT" " | cut -c -16)" = "/dev/mapper/luks" ]; then
    echo "UMASK=0077" > $CHROOT/etc/initramfs-tools/conf.d/initramfs-permissions
fi
if [ -d /sys/firmware/efi/efivars ]; then PKG=grub-efi-amd64; else PKG=grub-pc; fi
if timeout 120 chroot $CHROOT apt-get update >/dev/null 2>&1; then
  DEBIAN_FRONTEND=noninteractive timeout 300 chroot $CHROOT apt-get -y install $PKG || true
else
  echo "No internet: using bundled GRUB tools"
fi
[ -f $CHROOT/etc/default/grub ] || cat > $CHROOT/etc/default/grub <<YEOF
GRUB_DEFAULT=0
GRUB_TIMEOUT=3
GRUB_DISTRIBUTOR="Lumen OS"
GRUB_CMDLINE_LINUX_DEFAULT="quiet splash"
GRUB_CMDLINE_LINUX=""
YEOF
grep -q '^GRUB_DISABLE_OS_PROBER' $CHROOT/etc/default/grub || echo 'GRUB_DISABLE_OS_PROBER=false' >> $CHROOT/etc/default/grub
sed -i 's/^GRUB_DISTRIBUTOR=.*/GRUB_DISTRIBUTOR="Lumen OS"/' $CHROOT/etc/default/grub
exit 0
XEOF
chmod +x /usr/sbin/sources-media /usr/sbin/sources-final /usr/sbin/bootloader-config
# Passwords: no dictionary file is shipped (keeps it light), so turn the dictionary check off,
# and let people untick "require strong passwords" like on Windows
U=/etc/calamares/modules/users.conf
grep -q dictcheck "$U" || sed -i 's/^\(\s*\)- minclass=0/&\n\1- dictcheck=0/' "$U"
grep -q '^allowWeakPasswords' "$U" || printf 'allowWeakPasswords: true\nallowWeakPasswordsDefault: false\n' >> "$U"


# ---- "Install Lumen OS" launcher. The Debian installer package adds an "Install Debian"
# icon to the live desktop at login; rebrand both the menu entry and that icon.
# (The package is removed during installation, so installed systems don't get them.)
L=/usr/share/applications/calamares-install-debian.desktop
dpkg-divert --quiet --local --no-rename --add "$L"
cat > "$L" <<XEOF
[Desktop Entry]
Type=Application
Version=1.0
Name=Install $OS_NAME
GenericName=System Installer
Comment=Install $OS_NAME on this computer
Exec=calamares-install-debian
Icon=lumen-logo
Terminal=false
Categories=System;
Keywords=install;installer;calamares;
XEOF
S=/usr/bin/add-calamares-desktop-icon
dpkg-divert --quiet --local --no-rename --add "$S"
cat > "$S" <<'XEOF'
#!/bin/sh
# Lumen OS: put a trusted "Install Lumen OS" icon on the live desktop
DESKTOP=$(xdg-user-dir DESKTOP 2>/dev/null || echo "$HOME/Desktop")
[ -n "$DESKTOP" ] || DESKTOP="$HOME/Desktop"
mkdir -p "$DESKTOP"
F="$DESKTOP/install-lumen-os.desktop"
cp /usr/share/applications/calamares-install-debian.desktop "$F"
chmod +x "$F"
gio set --type=string "$F" metadata::trusted true 2>/dev/null
gio set --type=string "$F" metadata::xfce-exe-checksum "$(sha256sum "$F" | cut -f1 -d' ')" 2>/dev/null
exit 0
XEOF
chmod +x "$S"
rm -f /usr/share/applications/install-debian.desktop

# ---- Sign the live user in automatically (live session only, via a live-config hook)
mkdir -p /lib/live/config
cat > /lib/live/config/2000-lumen-autologin <<'XEOF'
#!/bin/sh
U=lumen
for p in $(cat /proc/cmdline); do
  case "$p" in username=*|live-config.username=*) U="${p#*username=}" ;; esac
done
mkdir -p /etc/lightdm/lightdm.conf.d
printf '[Seat:*]\nautologin-user=%s\nautologin-user-timeout=0\nautologin-session=xfce\n' "$U" \
  > /etc/lightdm/lightdm.conf.d/90-live-autologin.conf
XEOF
chmod +x /lib/live/config/2000-lumen-autologin
rm -f /lib/live/config/2000-lumen-desktop

# ---- Initramfs with live-boot
update-initramfs -u -k all >/dev/null 2>&1 || update-initramfs -c -k all
