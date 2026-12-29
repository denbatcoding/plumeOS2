#!/bin/bash
# Сборка тестового ISO plumeOS (Ubuntu 24.04 + KDE Plasma). Запускать от root на Ubuntu 24.04.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
W=${W:-/var/tmp/plume}; R=$W/root; I=$W/iso
OUT=${OUT:-$PWD/plumeOS-0.2.iso}
M=http://archive.ubuntu.com/ubuntu

apt-get update
apt-get install -y python3 debootstrap squashfs-tools xorriso grub-pc-bin grub-efi-amd64-bin grub-common mtools

rm -rf "$W"; mkdir -p "$R" "$I/casper" "$I/boot/grub"
debootstrap --variant=minbase noble "$R" "$M"
cat > "$R/etc/apt/sources.list" <<E
deb $M noble main restricted universe multiverse
deb $M noble-updates main restricted universe multiverse
deb http://security.ubuntu.com/ubuntu noble-security main restricted universe multiverse
E
cp /etc/resolv.conf "$R/etc/resolv.conf"
trap 'umount -R "$R/dev" "$R/proc" "$R/sys" 2>/dev/null || true' EXIT
mount --rbind /dev "$R/dev"; mount --make-rslave "$R/dev"
mount -t proc proc "$R/proc"; mount -t sysfs sys "$R/sys"
printf '#!/bin/sh\nexit 101\n' > "$R/usr/sbin/policy-rc.d"; chmod +x "$R/usr/sbin/policy-rc.d"

chroot "$R" apt-get update
chroot "$R" apt-get -y dist-upgrade
chroot "$R" apt-get install -y --no-install-recommends \
  linux-image-virtual casper initramfs-tools systemd-sysv sudo dbus-x11 locales \
  xorg sddm sddm-theme-breeze plasma-desktop plasma-workspace kwin-x11 systemsettings breeze \
  plasma-nm plasma-pa kscreen konsole dolphin kate falkon kde-config-sddm \
  network-manager pipewire-audio wireplumber ca-certificates \
  spice-vdagent qemu-guest-agent open-vm-tools-desktop virtualbox-guest-x11 \
  calamares qml-module-qtquick2 qml-module-qtquick-window2 squashfs-tools rsync dosfstools e2fsprogs \
  grub-pc grub-efi-amd64-bin grub2-common efibootmgr polkitd pkexec polkit-kde-agent-1 qdbus-qt5 \
  zram-tools fonts-noto-core fonts-roboto-unhinted language-pack-ru language-pack-kde-ru
# модули ядра modules-extra должны быть от той же версии, что и ядро
chroot "$R" sh -c 'v=$(ls /lib/modules | sort -V | tail -1); apt-get install -y linux-modules-extra-$v'

chroot "$R" locale-gen ru_RU.UTF-8 en_US.UTF-8
echo 'LANG=ru_RU.UTF-8' > "$R/etc/default/locale"
printf 'XKBLAYOUT="us,ru"\nXKBOPTIONS="grp:alt_shift_toggle"\n' > "$R/etc/default/keyboard"
ln -sf /usr/share/zoneinfo/Europe/Moscow "$R/etc/localtime"

cat > "$R/etc/casper.conf" <<E
export USERNAME="plume"
export USERFULLNAME="plumeOS"
export HOST="plumeos"
export BUILD_SYSTEM="Ubuntu"
export FLAVOUR="plumeOS"
E
mkdir -p "$R/etc/sddm.conf.d" "$R/etc/xdg/autostart" "$R/usr/share/plumeos"
printf '[Autologin]\nUser=plume\nSession=plasma\n[Theme]\nCurrent=breeze\n' > "$R/etc/sddm.conf.d/plume.conf"

# цветовая схема Plume на основе Breeze Dark
python3 - "$R/usr/share/color-schemes" <<'PY2'
import re,sys
d=sys.argv[1]; t=open(d+'/BreezeDark.colors',encoding='utf-8').read()
sec=''; out=[]
for l in t.splitlines():
    if l.startswith('['): sec=l
    k=l.split('=')[0]
    if sec.startswith('[Colors:'):
        sel=sec.startswith('[Colors:Selection')
        v={'BackgroundNormal':'208,188,255' if sel else '33,31,38' if 'Window' in sec or 'Header' in sec else '54,52,59' if 'Button' in sec else '20,18,24',
           'BackgroundAlternate':'182,157,248' if sel else '43,41,48',
           'DecorationFocus':'208,188,255','DecorationHover':'182,157,248'}.get(k)
        if sel and k.startswith('Foreground'): v='42,20,88'
        if v: l=k+'='+v
    if k=='ColorScheme': l='ColorScheme=Plume'
    if k=='Name' or k.startswith('Name['): l=k+'=Plume'
    out.append(l)
open(d+'/Plume.colors','w',encoding='utf-8').write('\n'.join(out)+'\n')
PY2
{ cat "$R/usr/share/color-schemes/Plume.colors"; cat <<E
[KDE]
LookAndFeelPackage=org.kde.breezedark.desktop
[Icons]
Theme=breeze-dark
E
} > "$R/etc/xdg/kdeglobals"
sed -i 's/^\[General\]$/[General]\nfont=Roboto,11,-1,5,50,0,0,0,0,0/' "$R/etc/xdg/kdeglobals"
printf '[Layout]\nUse=true\nLayoutList=us,ru\nOptions=grp:alt_shift_toggle\nResetOldOptions=true\n' > "$R/etc/xdg/kxkbrc"
cat > "$R/etc/xdg/kscreenlockerrc" <<E
[Daemon]
Autolock=false
LockOnResume=false
[Greeter][Wallpaper][org.kde.image][General]
Image=file:///usr/share/plumeos/wallpaper.svg
E
printf '[General]\nbackground=/usr/share/plumeos/wallpaper.svg\ntype=image\n' > "$R/usr/share/sddm/themes/breeze/theme.conf.user"
printf '[Formats]\nLANG=ru_RU.UTF-8\n[Translations]\nLANGUAGE=ru\n' > "$R/etc/xdg/plasma-localerc"

cat > "$R/usr/share/plumeos/wallpaper.svg" <<E
<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="1080">
<rect width="1920" height="1080" fill="#141218"/>
<circle cx="1250" cy="360" r="290" fill="#2f2a3d"/>
<rect x="800" y="640" width="700" height="290" rx="145" transform="rotate(-28 1150 785)" fill="#d0bcff" opacity=".35"/>
<rect x="640" y="380" width="280" height="280" rx="95" transform="rotate(18 780 520)" fill="#b69df8" opacity=".6"/>
<circle cx="1530" cy="650" r="105" fill="#efb8c8" opacity=".65"/>
<text x="220" y="170" font-family="Roboto" font-size="90" font-weight="900" fill="#d0bcff">plumeOS</text>
</svg>
E
cat > "$R/usr/share/plumeos/first-run.sh" <<'E'
#!/bin/sh
[ -e "$HOME/.plume-done" ] && exit 0
sleep 5
plasma-apply-colorscheme Plume
qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript '
var p = panels()[0];
p.height = 58; p.alignment = "center";
try { p.floating = true; } catch (e) {}
var d = desktops()[0];
d.addWidget("org.kde.plasma.digitalclock", 60, 260, 460, 220);
'
id=$(qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript 'print(panels()[0].id)')
kwriteconfig5 --file plasmashellrc --group PlasmaViews --group "Panel $id" --key floating 1
sleep 3
systemctl --user restart plasma-plasmashell.service
plasma-apply-wallpaperimage /usr/share/plumeos/wallpaper.svg && touch "$HOME/.plume-done"
E
chmod +x "$R/usr/share/plumeos/first-run.sh"
printf '[Desktop Entry]\nType=Application\nName=plumeOS first run\nExec=/usr/share/plumeos/first-run.sh\n' > "$R/etc/xdg/autostart/plume-first.desktop"
printf 'ALGO=zstd\nPERCENT=50\n' > "$R/etc/default/zramswap"
printf 'network:\n  version: 2\n  renderer: NetworkManager\n' > "$R/etc/netplan/01-nm.yaml"
chmod 600 "$R/etc/netplan/01-nm.yaml"
chroot "$R" systemctl enable NetworkManager sddm

# --- установщик Calamares ---
C=$R/etc/calamares; B=$C/branding/plumeos; mkdir -p "$C/modules" "$B"
cat > "$C/settings.conf" <<E
---
modules-search: [ local ]
sequence:
- show: [ welcome, locale, keyboard, partition, users, summary ]
- exec: [ partition, mount, unpackfs, machineid, fstab, locale, keyboard, localecfg, users, displaymanager, networkcfg, hwclock, shellprocess, packages, initramfs, grubcfg, bootloader, umount ]
- show: [ finished ]
branding: plumeos
prompt-install: true
dont-chroot: false
E
cat > "$B/branding.desc" <<E
---
componentName: plumeos
strings:
  productName: plumeOS
  shortProductName: plumeOS
  version: "0.2"
  shortVersion: "0.2"
  versionedName: plumeOS 0.2
  shortVersionedName: plumeOS 0.2
  bootloaderEntryName: plumeOS
images:
  productLogo: "logo.svg"
  productIcon: "logo.svg"
  productWelcome: "logo.svg"
slideshow: "show.qml"
slideshowAPI: 1
style:
  SidebarBackground: "#211f26"
  SidebarText: "#e6e0e9"
  SidebarBackgroundCurrent: "#d0bcff"
  SidebarTextCurrent: "#2a1458"
E
cat > "$B/logo.svg" <<E
<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128"><rect width="128" height="128" rx="44" fill="#d0bcff"/><path d="M40 96C44 58 66 34 96 30 92 62 72 84 40 96Z" fill="#2a1458"/></svg>
E
cat > "$B/show.qml" <<E
import QtQuick 2.0
Rectangle { color: "#141218"
  Text { anchors.centerIn: parent; text: "plumeOS устанавливается…"; color: "#d0bcff"; font.pixelSize: 32; font.bold: true } }
E
cat > "$C/modules/welcome.conf" <<E
---
requirements:
  requiredStorage: 8
  requiredRam: 2.0
  check: [ storage, ram, root ]
  required: [ storage, ram, root ]
geoip: { style: none }
E
printf -- '---\nregion: Europe\nzone: Moscow\n' > "$C/modules/locale.conf"
printf -- '---\nefiSystemPartition: /boot/efi\ndefaultFileSystemType: ext4\nuserSwapChoices: [ none, file ]\ninitialSwapChoice: file\npartitionLayout:\n  - { name: "", filesystem: ext4, mountPoint: /, size: "100%%" }\n' > "$C/modules/partition.conf"
printf -- '---\nunpack:\n  - source: /cdrom/casper/filesystem.squashfs\n    sourcefs: squashfs\n    destination: ""\n' > "$C/modules/unpackfs.conf"
cat > "$C/modules/users.conf" <<E
---
defaultGroups: [ sudo, audio, video, plugdev, netdev ]
sudoersGroup: sudo
setRootPassword: false
doAutologin: false
passwordRequirements: { minLength: 1, maxLength: -1 }
user: { shell: /bin/bash }
E
printf -- '---\ndisplaymanagers: [ sddm ]\nbasicSetup: false\n' > "$C/modules/displaymanager.conf"
cat > "$C/modules/shellprocess.conf" <<E
---
dontChroot: false
script:
  - "rm -f /etc/casper.conf /etc/sddm.conf.d/plume.conf /usr/share/applications/plume-install.desktop /etc/skel/Desktop/plume-install.desktop"
  - "printf '[Theme]\\\\nCurrent=breeze\\\\n' > /etc/sddm.conf.d/plume.conf"
  - "sed -i 's/=false$/=true/' /etc/xdg/kscreenlockerrc"
E
printf -- '---\nbackend: apt\nupdate_db: false\noperations:\n  - try_remove: [ casper, calamares ]\n' > "$C/modules/packages.conf"
printf -- '---\nefiBootLoader: grub\nkernelSearchPath: "/boot"\ngrubInstall: grub-install\ngrubMkconfig: grub-mkconfig\ngrubCfg: /boot/grub/grub.cfg\ninstallEFIFallback: true\n' > "$C/modules/bootloader.conf"
mkdir -p "$R/etc/skel/Desktop"
cat > "$R/usr/share/applications/plume-install.desktop" <<E
[Desktop Entry]
Type=Application
Name=Install plumeOS
Name[ru]=Установить plumeOS
Exec=sudo -E calamares
Icon=/etc/calamares/branding/plumeos/logo.svg
Categories=System;
E
install -m755 "$R/usr/share/applications/plume-install.desktop" "$R/etc/skel/Desktop/"

rm "$R/usr/sbin/policy-rc.d"
chroot "$R" update-initramfs -u
chroot "$R" apt-get clean
rm -rf "$R"/var/lib/apt/lists/* "$R"/tmp/*
: > "$R/etc/machine-id"
ln -sf /run/systemd/resolve/stub-resolv.conf "$R/etc/resolv.conf"
umount -R "$R/dev" "$R/proc" "$R/sys"; trap - EXIT

cp "$(ls "$R"/boot/vmlinuz-* | sort -V | tail -1)" "$I/casper/vmlinuz"
cp "$(ls "$R"/boot/initrd.img-* | sort -V | tail -1)" "$I/casper/initrd"
mksquashfs "$R" "$I/casper/filesystem.squashfs" -comp zstd -noappend -no-progress
cat > "$I/boot/grub/grub.cfg" <<E
set default=0
set timeout=5
menuentry "plumeOS" {
  linux /casper/vmlinuz boot=casper quiet splash ---
  initrd /casper/initrd
}
menuentry "plumeOS (безопасный режим видео)" {
  linux /casper/vmlinuz boot=casper nomodeset ---
  initrd /casper/initrd
}
E
grub-mkrescue -o "$OUT" "$I" -- -volid PLUMEOS
echo BUILD-OK; ls -lh "$OUT"
