# compresSO ArchISO + CompressOS-HAL

Este repositorio construye una imagen ArchISO separada de SliTaz. Usa el perfil releng de Arch, con Enlightenment/LXQt opcional, RADV/Vulkan y multimedia. **No es la ISO SliTaz Cocon**: Cocon pertenece a la variante SliTaz bare-metal.

## Integración CompressOS-HAL

El workflow clona un commit identificable de `CompressOS-HAL`, compila zVGA con Vulkan y lo integra en el overlay de ArchISO. La imagen contiene:

- `compresso-engine` y el worker `compresso-vulkan`.
- HAL de memoria: `memoryd.py`, métricas, benchmark, supervisor, `compressoctl`, configuración y unidades systemd.
- Un checkpoint de arranque que comprueba los componentes y emite `COMPRESSOS_ARCHISO_READY`.

**Seguridad de memoria:** se elimina `zram-generator` del perfil para evitar dos gestores ZRAM. `compresso-memoryd.service` se incluye pero queda deshabilitado. El usuario debe revisar `/etc/compresso/memory.conf` y comprobar `/proc/swaps` antes de iniciarlo manualmente. La ISO no cambia swap automáticamente durante el primer arranque.

## Construir

En un host Arch con `archiso`, `cmake`, `ninja`, `base-devel`, Vulkan headers/loader, `glslang` y `spirv-tools`:

```bash
git clone https://github.com/hegonhernandez-pixel/CompressOS-HAL.git ../CompressOS-HAL
cmake -S ../CompressOS-HAL/modules/zvga -B /tmp/compresso-zvga -G Ninja \
  -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/tmp/compresso
cmake --build /tmp/compresso-zvga
cmake --install /tmp/compresso-zvga
COMPRESSO_HAL_ROOT="$PWD/../CompressOS-HAL" \
COMPRESSO_ENGINE_PREFIX=/tmp/compresso \
  bash archiso/scripts/20-build-iso.sh
bash archiso/scripts/50-test-hybrid-boot.sh
```

La configuración exige `AMD_VULKAN=1`. El script `30-integrate-compresso-hal.sh` crea el overlay `profile/airootfs`; no activa el servicio de memoria.

## Artefactos y validación

El workflow `ArchISO + CompressOS-HAL` publica `CompressOS-ArchISO-HAL-x86_64.iso`, `SHA256SUMS`, `BUILD-MANIFEST.txt` y los logs de QEMU. Ejecuta pruebas headless BIOS y UEFI y requiere el checkpoint del HAL. La ejecución CI valida arranque virtual, no una GPU física ni rendimiento real.

## SliTaz y otras variantes

La ISO SliTaz bare-metal con Cocon, BIOS/UEFI y `compresso-ai-orchestrator` se construye en el repositorio `CompressOS-HAL`, rama `experimental/slitaz-bare-metal-iso`. ArchISO es un artefacto independiente y no se mezcla con esa imagen. Steam y LXD siguen fuera del perfil hasta integrar sus repositorios y dependencias.
