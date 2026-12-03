#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ISO="${1:-}"
if [[ -z "$ISO" ]]; then
  shopt -s nullglob
  images=("$ROOT"/out/*.iso)
  (("${#images[@]}" == 1)) || { echo "Se esperaba una ISO en out/." >&2; exit 1; }
  ISO="${images[0]}"
fi
[[ -s "$ISO" ]] || { echo "ISO inexistente o vacía: $ISO" >&2; exit 1; }
OVMF=""
for f in /usr/share/edk2/x64/OVMF_CODE.4m.fd /usr/share/edk2/x64/OVMF_CODE.fd /usr/share/edk2-ovmf/x64/OVMF_CODE.4m.fd /usr/share/OVMF/OVMF_CODE.fd; do
  [[ -s "$f" ]] && OVMF="$f" && break
done
[[ -n "$OVMF" ]] || { echo "No se encontró OVMF para validar UEFI." >&2; exit 1; }
boot_test() {
  mode="$1"
  log="$ROOT/out/boot-$mode.log"
  machine=pc
  [[ "$mode" == uefi ]] && machine=q35
  qemu_args=(-machine "$machine,accel=tcg" -m 4096 -smp 2 -vga std -boot d -display none -serial "file:$log" -monitor none -no-reboot -net none -cdrom "$ISO")
  echo "QEMU accelerator=tcg machine=$machine" >> "$ROOT/out/BUILD-MANIFEST.txt"
  if [[ "$mode" == uefi ]]; then
    qemu-system-x86_64 -bios "$OVMF" "${qemu_args[@]}" > "$ROOT/out/qemu-$mode.log" 2>&1 &
  else
    qemu-system-x86_64 "${qemu_args[@]}" > "$ROOT/out/qemu-$mode.log" 2>&1 &
  fi
  pid=$!
  trap 'kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true' RETURN
  for attempt in $(seq 1 360); do
    if grep -qs COMPRESSOS_ARCHISO_READY "$log" 2>/dev/null; then
      for marker in COMPRESSOS_ARCHISO_SERVICE_STARTED COMPRESSOS_ARCHISO_ZVGA_BINARIES_PRESENT COMPRESSOS_ARCHISO_MEMORY_MODULE_READY COMPRESSOS_ARCHISO_MEMORY_CLI_READY COMPRESSOS_ARCHISO_ZVGA_READY; do
        grep -qs "$marker" "$log"
      done
      kill "$pid" 2>/dev/null || true
      wait "$pid" 2>/dev/null || true
      trap - RETURN
      echo "ARCHISO_${mode^^}_READY"
      return 0
    fi
    kill -0 "$pid" 2>/dev/null || break
    sleep 1
  done
  tail -n 100 "$log" "$ROOT/out/qemu-$mode.log" 2>/dev/null || true
  kill "$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
  trap - RETURN
  echo "ArchISO $mode boot checkpoint not reached." >&2
  return 1
}
boot_test bios
boot_test uefi
