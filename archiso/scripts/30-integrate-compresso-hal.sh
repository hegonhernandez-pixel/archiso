#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HAL_ROOT="${1:-${COMPRESSO_HAL_ROOT:-}}"
ENGINE_PREFIX="${2:-${COMPRESSO_ENGINE_PREFIX:-}}"
[[ -n "$HAL_ROOT" && -d "$HAL_ROOT/modules/memory/src/compresso" ]] || { echo "COMPRESSO_HAL_ROOT debe apuntar a un checkout CompressOS-HAL." >&2; exit 2; }
[[ -n "$ENGINE_PREFIX" && -x "$ENGINE_PREFIX/bin/compresso-engine" && -x "$ENGINE_PREFIX/bin/compresso-vulkan" ]] || { echo "COMPRESSO_ENGINE_PREFIX debe contener compresso-engine y compresso-vulkan." >&2; exit 2; }
grep -qxF 'python' "$ROOT/profile/packages.x86_64" || echo python >> "$ROOT/profile/packages.x86_64"
grep -qxF 'vulkan-icd-loader' "$ROOT/profile/packages.x86_64" || echo vulkan-icd-loader >> "$ROOT/profile/packages.x86_64"
grep -qxF 'vulkan-radeon' "$ROOT/profile/packages.x86_64" || echo vulkan-radeon >> "$ROOT/profile/packages.x86_64"
if grep -qxF 'zram-generator' "$ROOT/profile/packages.x86_64"; then
  echo "zram-generator conflicts with the CompressOS memory configurator; remove it from packages.x86_64." >&2
  exit 1
fi
overlay="$ROOT/profile/airootfs"
install -d "$overlay/usr/bin" "$overlay/usr/libexec/compresso" "$overlay/etc/compresso" "$overlay/etc/modules-load.d" "$overlay/usr/lib/systemd/system" "$overlay/etc/systemd/system" "$overlay/etc/systemd/system/multi-user.target.wants" "$overlay/usr/share/doc/compresso-hal"
cp -a "$HAL_ROOT/modules/memory/src/compresso/." "$overlay/usr/libexec/compresso/"
install -m 0755 "$HAL_ROOT/modules/memory/scripts/compressoctl" "$overlay/usr/bin/compressoctl"
for helper in healthcheck.sh metrics.sh; do
  if [[ -f "$HAL_ROOT/modules/memory/scripts/$helper" ]]; then
    install -m 0755 "$HAL_ROOT/modules/memory/scripts/$helper" "$overlay/usr/libexec/compresso/$helper"
  fi
done
install -m 0644 "$HAL_ROOT/modules/memory/config/memory.conf" "$overlay/etc/compresso/memory.conf"
for unit in compresso-memoryd.service compresso-metricsd.service compresso-supervisord.service; do
  if [[ -f "$HAL_ROOT/modules/memory/systemd/$unit" ]]; then
    install -m 0644 "$HAL_ROOT/modules/memory/systemd/$unit" "$overlay/usr/lib/systemd/system/$unit"
  fi
done
install -m 0755 "$ENGINE_PREFIX/bin/compresso-engine" "$ENGINE_PREFIX/bin/compresso-vulkan" "$overlay/usr/bin/"
install -d "$overlay/usr/libexec/compresso"
cp -a "$ENGINE_PREFIX/libexec/compresso/compresso_engine" "$overlay/usr/libexec/compresso/"
install -m 0644 "$HAL_ROOT/modules/memory/README.md" "$overlay/usr/share/doc/compresso-hal/MEMORY-HAL.md" 2>/dev/null || true
install -m 0644 "$HAL_ROOT/modules/zvga/README.md" "$overlay/usr/share/doc/compresso-hal/ZVGA.md"
printf 'zram\n' > "$overlay/etc/modules-load.d/compresso-zram.conf"
cat > "$overlay/usr/bin/compresso-archiso-check" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
serial() { echo "$1" > /dev/ttyS0 2>/dev/null || true; }
serial COMPRESSOS_ARCHISO_SERVICE_STARTED
test -x /usr/bin/compresso-engine
test -x /usr/bin/compresso-vulkan
serial COMPRESSOS_ARCHISO_ZVGA_BINARIES_PRESENT
test -x /usr/bin/compressoctl
test -f /usr/libexec/compresso/memoryd.py
test -f /etc/compresso/memory.conf
test -f /usr/lib/systemd/system/compresso-memoryd.service
pacman -Qq zram-generator >/dev/null 2>&1 && { echo "Conflicting zram-generator is installed" >&2; exit 1; }
systemctl is-enabled compresso-memoryd.service 2>/dev/null | grep -qx enabled && { echo "Memory service must remain manual until reviewed" >&2; exit 1; }
python -m py_compile /usr/libexec/compresso/*.py
serial COMPRESSOS_ARCHISO_MEMORY_MODULE_READY
/usr/bin/compressoctl help >/dev/null
serial COMPRESSOS_ARCHISO_MEMORY_CLI_READY
/usr/bin/compresso-engine status >/dev/null
serial COMPRESSOS_ARCHISO_ZVGA_READY
serial COMPRESSOS_ARCHISO_READY
EOF
chmod 0755 "$overlay/usr/bin/compresso-archiso-check"
cat > "$overlay/etc/systemd/system/compresso-archiso-ready.service" <<'EOF'
[Unit]
Description=CompressOS ArchISO HAL readiness checkpoint
After=basic.target

[Service]
Type=oneshot
ExecStart=/usr/bin/compresso-archiso-check
StandardOutput=journal+console
StandardError=journal+console

[Install]
WantedBy=multi-user.target
EOF
ln -sfn ../compresso-archiso-ready.service "$overlay/etc/systemd/system/multi-user.target.wants/compresso-archiso-ready.service"
rm -f "$overlay/etc/systemd/system/multi-user.target.wants/compresso-memoryd.service"
