# cachyos-dotfiles

Instalador automático en un comando y dotfiles modulares para **Arch Linux (`archinstall` minimal) / CachyOS + Hyprland + Quickshell** con estética **OLED puro + anime sutil**, animaciones fluidas a 120 Hz, pantalla de inicio **SDDM OLED** (o **Ly**), barra superior plana (sin notch) y panel desplegable **Clanker IA** para telemetría GPU, IA local (Tintero) y lectura opcional de homelab.

Diseñado para instalación limpia en dual-boot (SSD dedicado junto a Windows 11 + BitLocker intacto) con CPU Ryzen 9, GPU NVIDIA RTX serie 40 (Wayland) y configuración de 3 monitores.

---

## Instalación rápida en 1 comando (`bootstrap.sh`)

Recién terminado un `archinstall` minimal o una instalación limpia de CachyOS (iniciando sesión con tu **usuario normal con `sudo`**, nunca como `root`):

```bash
curl -fsSL https://raw.githubusercontent.com/ak1ta4/cachyos-dotfiles/main/bootstrap.sh | bash
```

Pasando opciones al instalador (por ejemplo con Spicetify, Ly en lugar de SDDM o simulación `--dry-run`):

```bash
# Simulación completa sin tocar el sistema
curl -fsSL https://raw.githubusercontent.com/ak1ta4/cachyos-dotfiles/main/bootstrap.sh | bash -s -- --dry-run

# Instalación completa con Spicetify
curl -fsSL https://raw.githubusercontent.com/ak1ta4/cachyos-dotfiles/main/bootstrap.sh | bash -s -- --with-spicetify

# Usar Ly (TUI) en lugar de SDDM OLED
curl -fsSL https://raw.githubusercontent.com/ak1ta4/cachyos-dotfiles/main/bootstrap.sh | bash -s -- --dm ly
```

`bootstrap.sh` instala `git` si falta, clona (o actualiza por fast-forward sin tocar cambios locales) `~/cachyos-dotfiles` y lanza `install.sh` restaurando la entrada interactiva del terminal (`/dev/tty`). Además, si estás en Arch vanilla sin `paru` ni `yay`, el instalador compila e instala **`paru-bin`** automáticamente.

### Qué elegir en `archinstall` (instalación limpia)

Si partes de la ISO oficial de Arch Linux con `archinstall`, usa estos ajustes mínimos:

- **Discos / Particiones:** selecciona **solo el SSD dedicado para Linux**. **NO** toques, formatees ni montes el NVMe de Windows 11 / BitLocker.
- **Profile (Perfil):** **Minimal** (sin escritorio ni display manager; este instalador configura Hyprland, SDDM/Ly, NVIDIA y PipeWire).
- **User account (Usuario):** crea tu usuario normal y marca **Should user be a superuser (`sudo`)? -> Yes**. No ejecutes el instalador como `root`.
- **Network configuration (Red):** **Use NetworkManager** (el instalador lo habilita automáticamente si está presente).
- **Kernels:** `linux`, `linux-zen` o `linux-lts` en Arch (`linux-cachyos` en CachyOS). La fase 01 detecta el kernel en ejecución (`uname -r` + `pkgbase`) e instala las cabeceras `-headers` exactas.
- **Opcional (Arch vanilla):** si vas a usar Steam o juegos 32-bit, habilita `[multilib]` en `/etc/pacman.conf` (o en *Optional repositories* de `archinstall`) para instalar `lib32-nvidia-utils`. Si no está habilitado, el instalador lo omite con un aviso sin fallar.

---

## Características principales

- **Instalador 1-comando (`bootstrap.sh`) + auto-`paru`:** funciona directamente tras `archinstall` minimal o CachyOS limpio, detectando el kernel activo, instalando `paru-bin` si falta y sin sobrescribir otro Display Manager ya habilitado.
- **Pantalla de login OLED integrada (`--dm sddm|ly|none`):** por defecto instala **SDDM** con greeter X11 (la configuración más estable en NVIDIA multi-monitor 4K para evitar pantallas negras), tema integrado minimalista `#000000` + acento `#f03a65` sin descargas externas y sesión **Hyprland** preseleccionada.
- **Barra superior plana en Quickshell (QML):** solo en el monitor principal 4K, fondo OLED puro (`#000000` / `#050507`), borde de 1 px acentuado según tema, etiquetas de escritorios minimalistas en kanji (`一 二 三 四`), reloj con calendario desplegable, volumen/cambio de salida PipeWire, red, bandeja del sistema, cambio de tema en 1 clic y menú de energía.
- **Panel desplegable Clanker IA (`Alt + Q` / `Super + Shift + I`):**
  - Telemetría NVIDIA en directo (`nvidia-smi`: VRAM, utilización, temperatura y consumo).
  - Control de servicio local de IA (`systemd --user` para `tintero.service`: estado, modelo y botón Start/Stop).
  - Bloque opcional de cuota/actividad IA (muestra `Not configured` si no se configura).
  - Lector opcional de snapshot del homelab por SSH con caché de 60 s (totalmente parametrizado en `local.conf`).
  - Tolerante a fallos: nunca se cierra ni falla si faltan `nvidia-smi`, Tintero, SSH o endpoints.
- **Sistema de temas unificado (`themes/*.json`):** 3 presets OLED incluidos (`sakura`, `cyan`, `amber`) con cambio en vivo (`Ctrl + Alt + T`) para Quickshell, Hyprland, Hyprlock, Kitty, Rofi, Mako y fondos `swww`. Añadir un 4.º tema solo requiere soltar un `.json` en `themes/`.
- **Detección inteligente de 3 monitores:** empareja conectores por resolución/frecuencia nativa mediante `hyprctl monitors -j` para resistir cambios de nombres `DP-x`/`HDMI-x`.
- **Escritorios estilo GlazeWM:** escritorios `1–4` fijados por monitor (`Alt + 1..4` / `Alt + Shift + 1..4`) más escritorios `5–9` globales.
- **Instalador modular + rollback:** dividido en 5 fases con `--dry-run`, backup automático con timestamp y restauración con `./rollback.sh`.

---

## Instalación manual (si prefieres clonar primero)

```bash
git clone https://github.com/ak1ta4/cachyos-dotfiles.git ~/cachyos-dotfiles
cd ~/cachyos-dotfiles

# 1. Revisa qué hará antes de tocar nada
./install.sh --dry-run

# 2. Instalación completa (drivers, desktop + SDDM OLED, apps, CTF y dotfiles)
./install.sh
```

Si ya tienes todos los paquetes instalados y solo quieres enlazar los dotfiles:

```bash
./install.sh --only-dotfiles
```

---

## Opciones de `install.sh`

| Flag | Descripción |
| :--- | :--- |
| `--dry-run` | Muestra todos los pasos y comandos sin realizar ningún cambio en el sistema. |
| `--dm sddm\|ly\|none` | Gestor de sesiones a instalar y habilitar (`sddm` por defecto con tema OLED oscuro, `ly` TUI o `none` para arrancar desde TTY). Nunca sobrescribe otro DM ya activo (`gdm`, `lightdm`, etc.) sin avisar. |
| `--only-dotfiles` | Ejecuta únicamente la fase `05-dotfiles.sh` (backup, symlinks, carpetas de usuario, `local.conf` y tema inicial). |
| `--skip-apps` | Omite la fase `03-apps.sh` (Firefox, Discord, Spotify/Spicetify, wrapper de Orca). |
| `--skip-ctf` | Omite la fase `04-ctf-tools.sh` (toolkit CTF nativo). |
| `--with-seclists` | Incluye `seclists` en la fase 04 (omitido por defecto para cuidar el espacio en SSD). |
| `--with-spicetify` | Instala `spicetify-cli` automáticamente junto con Spotify en la fase 03. |
| `-h`, `--help` | Muestra la ayuda completa. |

### Fases del instalador (`scripts/install/`)

1. **`01-drivers.sh`:** detecta el kernel en ejecución (`uname -r` + `/usr/lib/modules/*/pkgbase`) e instala los `-headers` exactos (`linux-cachyos-headers`, `linux-headers`, `linux-zen-headers`, `linux-lts-headers`...), `nvidia-open-dkms`, `nvidia-utils`, `lib32-nvidia-utils` (si `[multilib]` está activo), `nvidia-settings`, PipeWire/WirePlumber/`pavucontrol`, BlueZ/`blueman`, `ntfs-3g`, `openssh`, servicios `nvidia-suspend`/`hibernate`/`resume`, `bluetooth`, `NetworkManager` y `/etc/modprobe.d/nvidia.conf` (`modeset=1 fbdev=1`) con copia previa.
2. **`02-desktop.sh`:** auto-bootstrap de `paru-bin` (si no existe `paru` ni `yay`), `hyprland`, `quickshell` (con fallback a `quickshell-git`), portales XDG, Qt5/Qt6 Wayland, `swww`, `rofi-wayland`/`rofi`, `mako`, `hyprlock`, `hypridle`, `kitty`, `grim`, `slurp`, `swappy`, `wl-clipboard`, `cliphist`, `polkit-kde-agent`, utilidades CLI, fuentes (`JetBrainsMono Nerd Font`, `Noto Sans CJK`, `Inter` con instalación tolerante a renombres), configuración de **SDDM OLED** (`DisplayServer=x11` + tema en `/usr/share/sddm/themes/cachyos-oled/` + Hyprland preseleccionado) o **Ly**, y activación limpia de `NetworkManager` y `bluetooth`.
3. **`03-apps.sh`:** garantiza `paru`/`yay`, instala Firefox, Discord, Spotify (con Spicetify opcional), wrapper `~/.local/bin/orca` (hereda `SSH_AUTH_SOCK` + entrada `.desktop` apuntando al AppImage oficial en `~/.local/share/orca/orca.AppImage`) y comprobación opcional de Obsidian.
4. **`04-ctf-tools.sh`:** garantiza `paru`/`yay`, instala el kit CTF nativo ligero y añade el usuario al grupo `wireshark`.
5. **`05-dotfiles.sh`:** crea directorios base (`~/.config`, `~/.local/bin`, `~/.cache`, `~/Pictures/Screenshots`, `~/Pictures/Wallpapers/{sakura,cyan,amber}`), backup con timestamp en `~/.local/state/cachyos-dotfiles-backups/<ts>/`, symlinks en `~/.config/` y `~/.local/bin/`, inicialización de `~/.config/cachyos-dotfiles/local.conf` y generación del tema inicial (`sakura`).

---

## Atajos de teclado

| Atajo | Acción |
| :--- | :--- |
| `Alt + Enter` | Abrir terminal (`kitty`) |
| `Ctrl + Q` | Lanzador de aplicaciones (`rofi`) |
| `Alt + Q` / `Super + Shift + I` | Abrir/cerrar panel **Clanker IA** (Quickshell IPC) |
| `Alt + Shift + Q` | Cerrar ventana activa |
| `Alt + F` | Pantalla completa |
| `Alt + Shift + Space` | Alternar ventana flotante (centrada) |
| `Alt + T` | Alternar división/tiling (dwindle split) |
| `Alt + H/J/K/L` o `Alt + Flechas` | Mover foco entre ventanas |
| `Alt + Shift + H/J/K/L` o `Alt + Shift + Flechas` | Mover ventana en el layout |
| `Super + Shift + Left / Right` | Mover ventana entre monitores |
| `Alt + 1..4` / `Alt + Shift + 1..4` | Cambiar / mover ventana a escritorios 1–4 del monitor actual |
| `Alt + 5..9` / `Alt + Shift + 5..9` | Cambiar / mover ventana a escritorios globales 5–9 |
| `Super + Shift + S` | Captura de área (`grim` + `slurp` + `wl-copy` + `swappy`) |
| `Ctrl + Super + Shift + S` | Captura de pantalla completa del monitor activo |
| `Ctrl + Alt + T` | Siguiente tema OLED (`theme-apply.sh next`) |
| `Ctrl + Alt + W` | Siguiente fondo de pantalla (`swww`) |
| `Ctrl + Alt + Z` | Cambiar dispositivo de salida de audio (`wpctl`) |
| `Super + L` | Bloquear sesión (`hyprlock`) |

> En el módulo de audio de la barra: **rueda del ratón** sube/baja volumen, **clic izquierdo** silencia y **clic derecho** cambia de salida PipeWire.

---

## Temas y personalización

### Presets incluidos (`themes/`)

| Tema | Archivo | Acento | Kanji |
| :--- | :--- | :--- | :---: |
| **Sakura OLED** *(por defecto)* | `themes/sakura.json` | `#f03a65` / `#ff9eb5` | `桜` |
| **Cyber Cyan OLED** | `themes/cyan.json` | `#22d3ee` | `電` |
| **Amber OLED** | `themes/amber.json` | `#dd9958` | `琥` |

### Comandos manuales

```bash
theme-apply.sh list       # Lista los temas disponibles
theme-apply.sh cyan       # Aplica un tema concreto al instante
theme-apply.sh next       # Pasa al siguiente tema
```

El tema activo se guarda en `~/.cache/cachyos-theme` y los archivos generados viven en `~/.cache/cachyos-dotfiles/` y `~/.config/{rofi/theme.rasi,mako/config}` para no ensuciar nunca `git status`.

### Cómo añadir un 4.º tema

Solo tienes que copiar cualquiera de los JSON existentes en `themes/mi-tema.json`, ajustar `name`, `label`, `kanji`, `colors`, `terminal` y `wallpaper_dir`. El selector `Ctrl + Alt + T` y `theme-apply.sh` lo detectarán automáticamente sin editar ningún script.

---

## Configuración local (`local.conf`)

Durante la fase 05 se copia `config/local.conf.example` a `~/.config/cachyos-dotfiles/local.conf` (solo si no existe). Este archivo queda fuera de Git para mantener cualquier dato privado local a tu máquina:

| Variable | Uso |
| :--- | :--- |
| `DEFAULT_THEME` | Tema inicial por defecto (`sakura`, `cyan`, `amber`, …). |
| `WALLPAPER_ROOT` | Carpeta raíz de fondos con subcarpetas por tema (`~/Pictures/Wallpapers/sakura`, etc.). |
| `WORKSPACES_PER_MONITOR` | `"true"` para escritorios 1–4 independientes por monitor (estilo GlazeWM); `"false"` para 1–9 globales. |
| `RIGHT_MONITOR_OFFSET_Y` | Desplazamiento vertical del monitor derecho rotado (`-240` centra con 4K a escala 1.5; `0` alinea arriba). |
| `MONITOR_*_OVERRIDE` | Permite forzar conectores concretos (`DP-1`, etc.) si prefieres omitir la detección automática. |
| `TINTERO_SERVICE` / `TINTERO_MODEL_PATH` / `TINTERO_PORT` | Unidad `systemd --user` y ruta del modelo GGUF para IA local. |
| `AI_QUOTA_CMD` / `AI_QUOTA_URL` | Comando o endpoint JSON opcional para mostrar cuota/actividad IA en Clanker IA. |
| `HOMELAB_SSH_TARGET` / `HOMELAB_SNAPSHOT_CMD` | Alias SSH (`~/.ssh/config`) y comando remoto opcional para leer el snapshot del homelab (caché 60 s). |
| `SCREENSHOT_DIR` | Carpeta donde se guardan las capturas de pantalla. |

---

## Configuración de 3 monitores

`scripts/monitor-detect.sh` se ejecuta al iniciar Hyprland, consulta `hyprctl monitors -j` y asigna automáticamente el layout según resolución nativa:

| Rol | Resolución y Hz | Escala | Posición | Rotación | Escritorios |
| :--- | :--- | :---: | :--- | :---: | :--- |
| **Centro (Principal)** | `3840x2160 @ 120 Hz` | `1.5` | `2560x0` | Normal | `1–4` (barra superior solo aquí) |
| **Izquierda** | `2560x1440 @ 144 Hz` | `1.0` | `0x0` | Normal | `11–14` (`Alt + 1..4` estando en este monitor) |
| **Derecha (Vertical)** | `1920x1080 @ 144 Hz` | `1.0` | `5120x-240` | `transform 1` | `21–24` (`Alt + 1..4` estando en este monitor) |

Si conectas un monitor distinto o cambias los cables de puerto DisplayPort/HDMI, solo tienes que volver a lanzar `monitor-detect.sh`.

---

## Kit CTF nativo (`04-ctf-tools.sh`)

Selección curada para mantener ligero un SSD de 223 GB (sin volcar todos los repositorios de BlackArch):

- **Red y enumeración:** `nmap`, `tcpdump`, `wireshark-qt`, `openbsd-netcat`, `socat`, `curl`, `python-impacket` / `impacket`, `enum4linux-ng` (best-effort AUR/pipx).
- **Web y fuzzing:** `ffuf`, `gobuster`, `feroxbuster`, `burpsuite`, `sqlmap`.
- **Explotación y cracking:** `metasploit`, `john`, `hashcat`, `hydra`.
- **Binarios / reversing / firmware:** `gdb`, `radare2`, `binwalk`.
- **Opcional:** `seclists` solo si pasas `--with-seclists`.

> El instalador añade tu usuario al grupo `wireshark` para capturar paquetes sin root; cierra sesión y vuelve a entrar tras instalar.

---

## Rollback

Cada ejecución de `05-dotfiles.sh` guarda tus archivos anteriores y un manifiesto en `~/.local/state/cachyos-dotfiles-backups/<timestamp>/`.

```bash
./rollback.sh --list        # Lista backups disponibles
./rollback.sh --dry-run     # Comprueba qué restauraría
./rollback.sh               # Restaura el backup más reciente
./rollback.sh <timestamp>   # Restaura un backup concreto
```

---

## Notas de seguridad y dual-boot

- **Windows 11 + BitLocker:** ningún script de este repositorio formatea, redimensiona, monta ni toca particiones, cargadores EFI de Windows ni discos cifrados con BitLocker.
- **Discos de datos NTFS secundarios (manual):** si deseas montar un disco de datos NTFS adicional (sin BitLocker), usa `ntfs-3g` con `nofail` en `/etc/fstab` para no bloquear nunca el arranque:
  ```fstab
  UUID=<TU_UUID_NTFS>  /mnt/datos  ntfs-3g  defaults,nofail,uid=1000,gid=1000,dmask=022,fmask=133  0  0
  ```
- **Privacidad:** este repositorio está pensado para ser público. Nunca guardes IPs privadas, claves SSH, tokens o correos personales en archivos versionados; usa siempre `~/.config/cachyos-dotfiles/local.conf` y `~/.ssh/config`.

---

## Licencia

MIT — ver [LICENSE](LICENSE).
