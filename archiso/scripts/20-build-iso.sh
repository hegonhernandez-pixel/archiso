#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

source config/selection.conf

echo "=== Generando Perfil de Archiso ==="
rm -rf out work logs
mkdir -p profile logs out work

if [[ ! -f profile/profiledef.sh ]]; then
    cp -a /usr/share/archiso/configs/releng/. profile/
fi

# CI serial console: make BIOS and UEFI boot progress observable in QEMU.
while IFS= read -r -d '' cfg; do
    case "$cfg" in
        */syslinux/*.cfg)
            sed -i -E '/^[[:space:]]*APPEND[[:space:]]/ { /console=ttyS0/! s/$/ console=ttyS0,115200n8 console=tty0/; }' "$cfg"
            ;;
        */efiboot/*.conf)
            sed -i -E '/^[[:space:]]*options[[:space:]]/ { /console=ttyS0/! s/$/ console=ttyS0,115200n8 console=tty0/; }' "$cfg"
            ;;
        */grub/*.cfg)
            sed -i -E '/^[[:space:]]*linux(efi)?[[:space:]]/ { /console=ttyS0/! s/$/ console=ttyS0,115200n8 console=tty0/; }' "$cfg"
            ;;
    esac
done < <(find profile -type f \( -path '*/syslinux/*.cfg' -o -path '*/efiboot/*.conf' -o -path '*/grub/*.cfg' \) -print0)

cat > profile/packages.x86_64 <<'PKG'
base
syslinux
linux
linux-firmware
mkinitcpio
mkinitcpio-archiso
mkinitcpio-nfs-utils
nbd
arch-install-scripts
grub
efibootmgr
squashfs-tools
dosfstools
e2fsprogs
mtools
libisoburn
networkmanager
sudo
git
btrfs-progs
zstd
lz4
xz
xorg-server
lightdm
lightdm-gtk-greeter
mesa
libdrm
vulkan-icd-loader
python
vulkan-tools
PKG

addpkg(){ grep -qxF "$1" profile/packages.x86_64 || echo "$1" >> profile/packages.x86_64; }

[[ "$ENLIGHTENMENT" == 1 ]] && addpkg enlightenment
if [[ "$AMD_VULKAN" == 1 ]]; then
    addpkg vulkan-radeon
fi
if [[ "$LXQT" == 1 ]]; then
    addpkg lxqt-session
    addpkg lxqt-panel
    addpkg pcmanfm-qt
fi
if [[ "$PIPEWIRE" == 1 ]]; then
    addpkg pipewire
    addpkg pipewire-pulse
    addpkg wireplumber
fi
if [[ "$DEV_TOOLS" == 1 ]]; then
    addpkg base-devel
    addpkg cmake
fi
if [[ "$FONTS" == 1 ]]; then
    addpkg noto-fonts
    addpkg ttf-dejavu
fi
if [[ "$STEAM" == 1 || "$LXD" == 1 ]]; then
    echo "STEAM y LXD requieren integrar sus repositorios y dependencias antes de construir." >&2
    exit 2
fi
[[ "$AMD_VULKAN" == 1 ]] || { echo "CompressOS-HAL zVGA requiere AMD_VULKAN=1." >&2; exit 2; }
: "${COMPRESSO_HAL_ROOT:?Define COMPRESSO_HAL_ROOT con un checkout de CompressOS-HAL.}"
: "${COMPRESSO_ENGINE_PREFIX:?Define COMPRESSO_ENGINE_PREFIX con el prefijo CMake de zVGA.}"
bash "$ROOT/scripts/30-integrate-compresso-hal.sh" "$COMPRESSO_HAL_ROOT" "$COMPRESSO_ENGINE_PREFIX"
if [[ "$ALSA" == 1 ]]; then
    addpkg alsa-utils
    addpkg alsa-ucm-conf
fi
[[ "$FFMPEG" == 1 ]] && addpkg ffmpeg
if [[ "$RETROARCH" == 1 ]]; then
    addpkg retroarch
    addpkg libretro-core-info
fi

LOG="logs/build-$(date +%Y%m%d-%H%M%S).log"
echo "=== Ejecutando mkarchiso ==="

if [[ $EUID -eq 0 ]]; then
    mkarchiso -v -w work -o out profile 2>&1 | tee "$LOG"
else
    sudo mkarchiso -v -w work -o out profile 2>&1 | tee "$LOG"
fi

shopt -s nullglob
isos=(out/*.iso)
(("${#isos[@]}" == 1)) || { echo "Se esperaba exactamente una ISO en out/." >&2; exit 1; }
mv "${isos[0]}" out/CompressOS-ArchISO-HAL-x86_64.iso
{
    echo "archiso_profile=releng"
    echo "archiso_commit=$(git -C "$ROOT/.." rev-parse HEAD 2>/dev/null || echo unknown)"
    echo "compressos_hal_commit=$(git -C "$COMPRESSO_HAL_ROOT" rev-parse HEAD)"
    sha256sum out/CompressOS-ArchISO-HAL-x86_64.iso
} > out/BUILD-MANIFEST.txt
(cd out && sha256sum CompressOS-ArchISO-HAL-x86_64.iso > SHA256SUMS)
echo "=== Compilación completada exitosamente ==="
