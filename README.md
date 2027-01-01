# akit4-dotfiles

Dotfiles modulares e instalador automático en 1 comando para **Arch Linux (`linux-zen` / `archinstall` minimal) y Arch Linux** con **Hyprland `0.57+` (API Lua)**, **Quickshell (QML)**, estética **OLED puro + islas flotantes**, soporte **NVIDIA RTX Wayland** sin parpadeos ni pantallazos negros HDR, y configuración inteligente de **3 monitores**.

Validado en vivo en hardware real: **Ryzen 9 5900X + NVIDIA RTX 4070 12 GB (`nvidia-open-dkms`) + 32 GB RAM + 3 monitores (LG Ultragear 1440p 144 Hz izq · Asus ROG PG27UCWM 4K OLED 240 Hz centro · AOC 1080p 144 Hz vertical der)** en dual-boot seguro junto a Windows 11 + BitLocker intacto.

---

## Instalación rápida en 1 comando (`bootstrap.sh`)

Recién terminado un `archinstall` minimal o Arch Linux limpio (siempre con tu **usuario normal con `sudo`**, nunca como `root`):

> **Tip en TTY minimal:** si el teclado arranca en inglés antes de iniciar Hyprland, ejecuta `sudo loadkeys es`.

```bash
curl -fsSL https://raw.githubusercontent.com/ak1ta4/akit4-dotfiles/main/bootstrap.sh | bash
```

Opciones útiles:

```bash
# Simulación completa sin tocar el sistema
curl -fsSL https://raw.githubusercontent.com/ak1ta4/akit4-dotfiles/main/bootstrap.sh | bash -s -- --dry-run

# Instalación con Spicetify o con Ly en lugar de SDDM OLED
curl -fsSL https://raw.githubusercontent.com/ak1ta4/akit4-dotfiles/main/bootstrap.sh | bash -s -- --with-spicetify
curl -fsSL https://raw.githubusercontent.com/ak1ta4/akit4-dotfiles/main/bootstrap.sh | bash -s -- --dm ly
```

### Instalación manual

```bash
git clone https://github.com/ak1ta4/akit4-dotfiles.git ~/akit4-dotfiles
cd ~/akit4-dotfiles
./install.sh --dry-run   # Revisa qué hará
./install.sh             # Instalación completa (fases 01 a 05)
./install.sh --only-dotfiles  # Solo symlinks, backup y tema
```

---

## Características principales

- **Hyprland `0.57+` 100% Lua ([config/hypr/hyprland.lua](config/hypr/hyprland.lua)):**
  - Todos los atajos envueltos en callbacks Lua (`run()` / `dsp()`) compatibles con `0.57.2`, distribución de teclado español (`es`), y optimizaciones NVIDIA Wayland (`vrr = 0` en escritorio, `direct_scanout = 0`, `cm_auto_hdr = 0`, `cm_enabled = false`, `not_shown_fifo_lock = 2`) para eliminar flickering en multi-monitor mixto, pantallazos negros wide-gamut/HDR al entrar en pantalla completa y superficies EGL en blanco al mover ventanas.
- **Barra Quickshell en islas flotantes OLED ([config/quickshell/components/Bar.qml](config/quickshell/components/Bar.qml)):**
  - Barra plana superior (sin notch) **exclusivamente en el monitor 4K primario**, con 3 islas redondeadas con borde reactivo al tema:
    - **Izquierda:** lanzador de apps (clic abre Rofi), escritorios `1–4` estilo GNOME, y título de ventana activa.
    - **Centro:** reloj + fecha con calendario flotante (`exclusiveZone: 0`, nunca empuja ventanas).
    - **Derecha:** **cuota en vivo `agy` (`5h` y semanal `7d`)** directa en la barra, telemetría GPU/IA (clic abre **Clanker IA**), volumen PipeWire (scroll volumen · clic izq silencia · clic der cambia salida), red, bandeja del sistema, ayuda de atajos (`󰌌`), cambio de tema OLED en 1 clic (`󰏘`) y menú de energía.
- **Alt+Tab nativo a 120 Hz estilo Windows ([config/quickshell/components/AltTabOverlay.qml](config/quickshell/components/AltTabOverlay.qml)):**
  - Tarjetas horizontales OLED centradas con foco exclusivo de teclado: mantén `Alt`, pulsa `Tab` para ciclar por todas las ventanas (incluida la marcada como `ACTUAL`) y **suelta `Alt`** para cambiar al instante sin pulsar Enter.
- **Lanzador Rofi centrado-superior en monitor primario ([config/rofi/config.rasi](config/rofi/config.rasi)):**
  - Abre siempre en el monitor 4K principal con fondo sutil semitransparente: **clic fuera cierra el lanzador**, clic en una app la abre al instante y `Ctrl + Q` hace toggle.
- **Panel IA & GPU ([config/quickshell/components/ClankerPanel.qml](config/quickshell/components/ClankerPanel.qml)):**
  - Telemetría NVIDIA en vivo (`nvidia-smi`), control Start/Stop y selector de modelo de IA local (`systemd --user` `tintero.service`), gráfica sparkline en vivo de tok/s (Gen/Prefill) + aceptación MTP, y cuotas `agy` y OpenCode Go.
- **3 monitores automáticos estilo GNOME ([scripts/monitor-detect.sh](scripts/monitor-detect.sh), [scripts/monitor-focus.sh](scripts/monitor-focus.sh)):**
  - Empareja conectores por resolución nativa máxima (inmune a cambios `DP-x`/`HDMI-x`), fija escritorios `1–4` en el monitor primario y espacios fijos `L`/`R` en los monitores laterales.
- **Temas OLED en vivo (`themes/*.json`) + `awww`:**
  - Presets `sakura`, `cyan` y `amber` actualizando al instante Hyprland, Quickshell, Kitty, Rofi, Mako (anclado siempre al monitor primario) y fondos vía `awww` (con fallback a `swww`).
- **Kitty ergonómico ([config/kitty/kitty.conf](config/kitty/kitty.conf)):**
  - `Ctrl + C` copia si hay texto seleccionado o manda `SIGINT` si no (`copy_or_interrupt`), `Ctrl + V` / `Ctrl + Shift + V` / clic derecho pegan, `remember_window_size no` para adaptarse al tiling y recarga en vivo sin errores.

---

## Atajos de teclado

| Atajo | Acción |
| :--- | :--- |
| `Super` / `Alt + F2` | Lanzador de apps Rofi (siempre en monitor primario; clic fuera cierra) |
| `Alt + Tab` / `Super + Tab` | Selector visual de ventanas estilo Windows (mantén `Alt`, cicla con `Tab`, suelta `Alt`) |
| `Ctrl + 1 … 9` | Cambiar de pestaña en Firefox (`Alt + 1 … 9` queda solo para el resto de apps) |
| `Ctrl + Alt + T` / `Super + Enter` | Abrir terminal (`kitty`) |
| `Super + E` / `Super + Shift + E` | Gestor de archivos en terminal (`yazi`) / GUI (`thunar`) |
| `Super + V` | Historial del portapapeles estilo Win+V (`cliphist` + Rofi) |
| `Ctrl + Q` / `Alt + F4` / `Super + Q` | Cerrar ventana activa |
| `Alt + F10` / `Super + F` | Maximizar / Pantalla completa |
| `Super + Shift + Space` | Alternar ventana flotante centrada |
| `Super + Flechas` (`← → ↑ ↓`) | Redimensionar ventana activa (`±80 px`) |
| `Alt + Shift + Flechas` | Mover/intercambiar ventana en el layout (y cruzar entre monitores) |
| `Super + 1 / 2 / 3` | Enfocar Pantalla 1 (Izq) / Pantalla 2 (Centro 4K) / Pantalla 3 (Der) |
| `Alt + Shift + 1 / 2 / 3` | Enviar ventana activa directo a Pantalla 1 / 2 / 3 |
| `Super + Alt + ← / →` | Cambiar de escritorio (`1–4` en monitor principal; `+ Shift` mueve la ventana) |
| `Super + Arrastrar izq / der` | Mover / redimensionar ventana con ratón |
| `Print` / `Super + Shift + S` | Captura de área directa al portapapeles (`grim` + `slurp` + `wl-copy` PNG) |
| `Shift + Print` | Captura de pantalla completa del monitor activo |
| `Super + Shift + I` / `Alt + Q` | Abrir/cerrar panel **Clanker IA** |
| `Super + Shift + T` | Siguiente tema OLED (`sakura` / `cyan` / `amber`) |
| `Super + Shift + W` | Siguiente fondo de pantalla (`awww`) |
| `Super + Shift + A` | Cambiar salida de audio PipeWire |
| `Super + L` | Bloquear pantalla (`hyprlock`) |
| `Super + F1` | Mostrar/ocultar guía rápida de atajos en pantalla |

---

## Configuración de 3 monitores

| Rol | Resolución y Hz | Escala | Posición | Rotación | Escritorios |
| :--- | :--- | :---: | :--- | :---: | :--- |
| **Pantalla 1 (Izquierda)** | `2560x1440 @ 144 Hz` | `1.0` | `0x0` | `0` (horizontal) | `L` (fijo) |
| **Pantalla 2 (Centro / Primaria)** | `3840x2160 @ 240 Hz` *(máx. auto)* | `1.5` | `2560x0` | `0` (horizontal) | `1–4` (barra + Rofi + Mako aquí) |
| **Pantalla 3 (Derecha)** | `1920x1080 @ 144 Hz` | `1.0` | `5120x-240` | `3` (vertical) | `R` (fijo) |

`scripts/monitor-detect.sh` selecciona automáticamente la mayor tasa de refresco disponible en `3840x2160` (p. ej. `240.02 Hz` en ASUS ROG PG27UCWM, fallback `120 Hz`). Si tu brazo vertical gira en sentido opuesto, cambia `RIGHT_MONITOR_TRANSFORM="1"` en `~/.config/akit4-dotfiles/local.conf` y ejecuta `monitor-detect.sh`.

---

## Fases del instalador (`scripts/install/`)

1. **`01-drivers.sh`:** detecta el kernel en ejecución (`linux-zen`, `linux`, `linux-arch`, etc.), instala sus `-headers`, `nvidia-open-dkms`, `nvidia-utils`, PipeWire/WirePlumber, BlueZ, `ntfs-3g`, `openssh` y `/etc/modprobe.d/nvidia.conf`.
2. **`02-desktop.sh`:** `paru-bin` (si falta), `hyprland`, `quickshell`, `awww`, `rofi`, `mako`, `hyprlock`, `hypridle`, `kitty`, `grim`, `slurp`, `wl-clipboard`, `cliphist`, `unzip`, `yazi`, `thunar`, `papirus-icon-theme`, fuentes (`JetBrainsMono Nerd Font`, `Inter`, `Noto Sans CJK`) y **SDDM OLED** (`DisplayServer=x11` para estabilidad NVIDIA 4K) o **Ly**.
3. **`03-apps.sh`:** `firefox`, `discord`, `spotify-launcher`, `obsidian`, `unzip` + `spicetify-cli` opcional y wrapper + `.desktop` de **Orca**. *(Orca se instala copiando su AppImage oficial en `~/.local/share/orca/orca.AppImage` con `chmod +x`, no mediante `pacman -S`; la fase 03 intenta descargarlo automáticamente si hay red).*
4. **`04-ctf-tools.sh`:** kit CTF nativo ligero (`nmap`, `wireshark-qt`, `ffuf`, `gobuster`, `feroxbuster`, `burpsuite`, `sqlmap`, `metasploit`, `john`, `hashcat`, `hydra`, `gdb`, `radare2`, `binwalk`).
5. **`05-dotfiles.sh`:** backup con timestamp en `~/.local/state/akit4-dotfiles-backups/`, symlinks de configs y scripts, añade de forma idempotente `export PATH="$HOME/.local/bin:$PATH"` a `~/.bashrc`, activa pestañas fijas en Thunar + timer de auto-borrado de capturas >7 días, crea `local.conf` y aplica el tema inicial.

---

## Troubleshooting

### Pantalla negra tras iniciar sesión en SDDM (VRAM saturada por IA local)
- **Causa:** si habilitas un motor de IA local pesado como servicio de usuario en el arranque (`systemctl --user enable tintero.service`), puede reservar ~9,8 GiB de los 12 GiB de VRAM antes de que Hyprland inicialice los 3 monitores (4K@240 Hz + 1440p@144 Hz + 1080p@144 Hz), provocando pantalla negra tras SDDM o errores `EGL_BAD_ALLOC`.
- **Solución recomendada:** mantener `tintero.service` **deshabilitado** en el arranque (`systemctl --user disable tintero.service`) y gestionarlo **bajo demanda** (`systemctl --user start|stop tintero.service` o desde el botón Start/Stop del panel **IA & GPU**). Con la VRAM libre, los 3 monitores a refresco máximo usan ~1,25 GiB de VRAM.
- **Recuperación si alguna vez vuelve a quedar en negro tras SDDM:**
  1. Reinicia y en el menú de **GRUB** pulsa **`e`** sobre la entrada de Arch Linux.
  2. Añade un espacio y **`3`** al final de la línea que empieza por `linux` (arranque en TTY modo texto sin entorno gráfico) y pulsa **`Ctrl + X`**.
  3. Inicia sesión con tu usuario y ejecuta:
     ```bash
     systemctl --user disable --now tintero.service
     sudo reboot
     ```

---

## Rollback y privacidad

- **Rollback:** `./rollback.sh --list` / `./rollback.sh --dry-run` / `./rollback.sh` restaura el backup anterior sin pérdida de archivos.
- **Dual-boot seguro:** ningún script toca, monta ni formatea discos/particiones de Windows 11 / BitLocker.
- **Repositorio público limpio:** nunca guardes IPs privadas, nombres de host personales, tokens ni claves SSH en archivos versionados; usa siempre `~/.config/akit4-dotfiles/local.conf` y `~/.ssh/config`.

---

## Licencia

MIT — ver [LICENSE](LICENSE).
