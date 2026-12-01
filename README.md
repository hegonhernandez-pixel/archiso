# compresSO ArchISO

El perfil parte de `releng` del paquete actual de Arch Linux. El repositorio contiene los scripts del proyecto y conserva el manual anterior en [README](README).

- `archiso/config/selection.conf`: selección de paquetes.
- `archiso/scripts/10-configure.sh`: edita la selección.
- `archiso/scripts/20-build-iso.sh`: genera el perfil, ISO y log.
- `archiso/scripts/40-test-boot.sh`: prueba gráfica con QEMU y KVM. Utiliza OVMF si lo encuentra.
- `archiso/generate_zip.sh`: exporta configuración y scripts.

En un host Arch con `archiso`, ejecutar:

```sh
bash archiso/scripts/10-configure.sh
bash archiso/scripts/20-build-iso.sh
bash archiso/scripts/40-test-boot.sh
```

Salida en `archiso/out/`. El perfil incluye RADV x86_64 y zram-generator. Steam y LXD quedan pendientes de integración. La validación de arranque, sesión gráfica y perfil HAL está pendiente. El [mapa de imágenes y FastRAM](https://github.com/hegonhernandez-pixel/CompressOS-HAL/blob/main/README.md#mapa-de-ramas-y-entregables) describe la referencia común.
