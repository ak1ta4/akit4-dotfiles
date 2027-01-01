#!/usr/bin/env bash
# =============================================================================
# Stage 05: Backup, Symlinks, local.conf Init & Initial Sakura Theme
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=../lib/common.sh
source "$SCRIPT_DIR/../lib/common.sh"

log_stage "Fase 05: Backup, enlaces simbolicos y configuracion inicial"

TS="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="$AKIT4_STATE_DIR/$TS"
MANIFEST_FILE="$BACKUP_DIR/manifest.tsv"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
BIN_HOME="$HOME/.local/bin"

if [[ "$DRY_RUN" != "1" ]]; then
    mkdir -p "$BACKUP_DIR/files" "$CONFIG_HOME" "$CONFIG_HOME/rofi" "$CONFIG_HOME/mako" \
        "$CACHE_HOME" "$BIN_HOME" "$HOME/.local/share/applications" \
        "$AKIT4_CONFIG_DIR" "$AKIT4_CACHE_DIR"
    printf '# action\tdest_path\tbackup_rel\n' > "$MANIFEST_FILE"
fi

# Safely backup existing path (if not already symlinked to the exact target) and create symlink
link_item() {
    local src="$1"
    local dst="$2"

    if [[ -L "$dst" ]]; then
        local current_target
        current_target="$(readlink -f "$dst" || true)"
        if [[ "$current_target" == "$(readlink -f "$src")" ]]; then
            log_info "Ya enlazado: $dst"
            return 0
        fi
    fi

    if [[ "$DRY_RUN" == "1" ]]; then
        if [[ -e "$dst" || -L "$dst" ]]; then
            log_info "[DRY-RUN] Backup $dst -> $BACKUP_DIR/files/"
        fi
        log_info "[DRY-RUN] ln -s $src -> $dst"
        return 0
    fi

    mkdir -p "$(dirname "$dst")"

    if [[ -e "$dst" || -L "$dst" ]]; then
        local rel_name
        rel_name="$(echo "$dst" | sed "s|^$HOME/||; s|/|__|g")"
        mv "$dst" "$BACKUP_DIR/files/$rel_name"
        printf 'restore\t%s\t%s\n' "$dst" "$rel_name" >> "$MANIFEST_FILE"
        log_info "Backup creado: $dst -> $BACKUP_DIR/files/$rel_name"
    else
        printf 'remove\t%s\t-\n' "$dst" >> "$MANIFEST_FILE"
    fi

    ln -s "$src" "$dst"
    log_ok "Enlazado: $dst -> $src"
}

# 1. Symlink config directories & individual files (rofi/mako keep generated theme files outside repo)
link_item "$AKIT4_REPO_ROOT/config/hypr"          "$CONFIG_HOME/hypr"
link_item "$AKIT4_REPO_ROOT/config/quickshell"    "$CONFIG_HOME/quickshell"
link_item "$AKIT4_REPO_ROOT/config/kitty"         "$CONFIG_HOME/kitty"
link_item "$AKIT4_REPO_ROOT/config/fastfetch"     "$CONFIG_HOME/fastfetch"
link_item "$AKIT4_REPO_ROOT/config/starship.toml" "$CONFIG_HOME/starship.toml"
link_item "$AKIT4_REPO_ROOT/config/rofi/config.rasi" "$CONFIG_HOME/rofi/config.rasi"
link_item "$AKIT4_REPO_ROOT/config/rofi/alttab.rasi" "$CONFIG_HOME/rofi/alttab.rasi"
link_item "$AKIT4_REPO_ROOT/config/gtk-3.0/gtk.css"      "$CONFIG_HOME/gtk-3.0/gtk.css"
link_item "$AKIT4_REPO_ROOT/config/gtk-3.0/gtk.css"      "$CONFIG_HOME/gtk-4.0/gtk.css"
link_item "$AKIT4_REPO_ROOT/config/gtk-3.0/settings.ini" "$CONFIG_HOME/gtk-3.0/settings.ini"
link_item "$AKIT4_REPO_ROOT/config/gtk-3.0/settings.ini" "$CONFIG_HOME/gtk-4.0/settings.ini"
link_item "$AKIT4_REPO_ROOT/config/Xresources"       "$HOME/.Xresources"
link_item "$AKIT4_REPO_ROOT/config/xsettingsd"       "$CONFIG_HOME/xsettingsd"
link_item "$AKIT4_REPO_ROOT/config/fontconfig/fonts.conf" "$CONFIG_HOME/fontconfig/fonts.conf"
link_item "$AKIT4_REPO_ROOT/config/spotify-launcher.conf" "$CONFIG_HOME/spotify-launcher.conf"
link_item "$AKIT4_REPO_ROOT/config/electron-flags.conf"   "$CONFIG_HOME/electron-flags.conf"
link_item "$AKIT4_REPO_ROOT/config/electron-flags.conf"   "$CONFIG_HOME/discord-flags.conf"
link_item "$AKIT4_REPO_ROOT/config/electron-flags.conf"   "$CONFIG_HOME/obsidian-flags.conf"
link_item "$AKIT4_REPO_ROOT/config/systemd/user/xdg-desktop-portal-gtk.service.d/override.conf" "$CONFIG_HOME/systemd/user/xdg-desktop-portal-gtk.service.d/override.conf"
link_item "$AKIT4_REPO_ROOT/config/xdg-desktop-portal/hyprland-portals.conf" "$CONFIG_HOME/xdg-desktop-portal/hyprland-portals.conf"
link_item "$AKIT4_REPO_ROOT/config/systemd/user/screenshot-cleanup.service" "$CONFIG_HOME/systemd/user/screenshot-cleanup.service"
link_item "$AKIT4_REPO_ROOT/config/systemd/user/screenshot-cleanup.timer"   "$CONFIG_HOME/systemd/user/screenshot-cleanup.timer"

# 2. Mark scripts executable & symlink helper scripts into ~/.local/bin
helper_scripts=(
    theme-apply.sh
    monitor-detect.sh
    monitor-focus.sh
    window-move-local.sh
    workspace-smart.sh
    wallpaper-next.sh
    audio-cycle.sh
    clipboard-backend.sh
    clipboard-menu.sh
    screenshot.sh
    screen-record.sh
    yazi-copy-files.sh
    clanker-toggle.sh
    clanker-gpu.sh
    clanker-tintero.sh
    clanker-opencode.sh
    clanker-codex.sh
    clanker-reminders.sh
    clanker-quota.sh
    clanker-audio.sh
    clanker-brightness.sh
    clanker-net.sh
    mado-system.sh
    mado-weather.sh
    mado-media.sh
    mado-audio-mixer.sh
    mado-net.sh
    mado-gamemode.sh
)

for sc in "${helper_scripts[@]}"; do
    src_script="$AKIT4_REPO_ROOT/scripts/$sc"
    if [[ -f "$src_script" ]]; then
        [[ "$DRY_RUN" != "1" ]] && chmod +x "$src_script"
        link_item "$src_script" "$BIN_HOME/$sc"
    fi
done

# Ensure installer, bootstrap & rollback scripts are executable too
if [[ "$DRY_RUN" != "1" ]]; then
    chmod +x "$AKIT4_REPO_ROOT/install.sh" "$AKIT4_REPO_ROOT/rollback.sh" "$AKIT4_REPO_ROOT"/scripts/install/*.sh
    [[ -f "$AKIT4_REPO_ROOT/bootstrap.sh" ]] && chmod +x "$AKIT4_REPO_ROOT/bootstrap.sh"
fi

# 3. Copy local.conf.example -> ~/.config/akit4-dotfiles/local.conf ONLY if missing
if [[ ! -f "$AKIT4_LOCAL_CONF" ]]; then
    if [[ "$DRY_RUN" == "1" ]]; then
        log_info "[DRY-RUN] Copiaria config/local.conf.example -> $AKIT4_LOCAL_CONF"
    else
        cp "$AKIT4_REPO_ROOT/config/local.conf.example" "$AKIT4_LOCAL_CONF"
        log_ok "Creado archivo local editable: $AKIT4_LOCAL_CONF"
    fi
else
    log_info "Conservando $AKIT4_LOCAL_CONF existente."
fi

# 4. Ensure ~/.local/bin is in PATH in ~/.bashrc (idempotent, needed for agy/orca/helper scripts)
if [[ "$DRY_RUN" == "1" ]]; then
    log_info "[DRY-RUN] Aseguraria export PATH=\"\$HOME/.local/bin:\$PATH\" en ~/.bashrc"
else
    touch "$HOME/.bashrc"
    if ! grep -qF '$HOME/.local/bin' "$HOME/.bashrc" && ! grep -qF '~/.local/bin' "$HOME/.bashrc"; then
        printf '\n# Added by akit4-dotfiles\nexport PATH="$HOME/.local/bin:$PATH"\nexport EDITOR=nano\n' >> "$HOME/.bashrc"
        log_ok "Añadido ~/.local/bin al PATH y EDITOR=nano en ~/.bashrc"
    fi
    # Ensure SSH from Kitty sends xterm-256color so remote servers never fail with 'xterm-kitty: unknown terminal type'
    mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
    touch "$HOME/.ssh/config" && chmod 600 "$HOME/.ssh/config"
    if ! grep -qF 'SetEnv TERM=xterm-256color' "$HOME/.ssh/config"; then
        printf '\nHost *\n    SetEnv TERM=xterm-256color\n' >> "$HOME/.ssh/config"
        log_ok "Añadido SetEnv TERM=xterm-256color a ~/.ssh/config"
    fi
fi

# 5. Ensure media/screenshot directories exist (matching screenshot.sh & wallpaper-next.sh)
load_local_conf
if [[ "$DRY_RUN" == "1" ]]; then
    log_info "[DRY-RUN] Crearia carpetas de usuario: $SCREENSHOT_DIR y $WALLPAPER_ROOT/{sakura,cyan,amber}"
else
    mkdir -p "$SCREENSHOT_DIR" "$WALLPAPER_ROOT/sakura" "$WALLPAPER_ROOT/cyan" "$WALLPAPER_ROOT/amber"
    log_ok "Carpetas de capturas y fondos listas: $SCREENSHOT_DIR"
fi

# 5. Generate initial theme files (restores saved/default theme; sakura on fresh install)
if [[ "$DRY_RUN" == "1" ]]; then
    log_info "[DRY-RUN] Aplicaria tema inicial '${DEFAULT_THEME:-sakura}' via theme-apply.sh"
else
    if command -v gsettings >/dev/null 2>&1; then
        gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' 2>/dev/null || true
        gsettings set org.gnome.desktop.interface gtk-theme 'Adwaita' 2>/dev/null || true
        gsettings set org.gnome.desktop.interface icon-theme 'Papirus-Dark' 2>/dev/null || true
        gsettings set org.gnome.desktop.interface font-name 'Inter 11' 2>/dev/null || true
        gsettings set org.gnome.desktop.interface text-scaling-factor 1.0 2>/dev/null || true
        gsettings set org.gtk.Settings.FileChooser window-size '(960, 640)' 2>/dev/null || true
        gsettings set org.gtk.gtk4.Settings.FileChooser window-size '(960, 640)' 2>/dev/null || true
    fi
    if command -v xfconf-query >/dev/null 2>&1; then
        xfconf-query -c thunar -p /misc-always-show-tabs -n -t bool -s true 2>/dev/null || true
        xfconf-query -c thunar -p /misc-open-new-window-as-tab -n -t bool -s true 2>/dev/null || true
        xfconf-query -c thunar -p /misc-middle-click-in-tab -n -t bool -s true 2>/dev/null || true
    fi
    systemctl --user daemon-reload 2>/dev/null || true
    systemctl --user enable --now screenshot-cleanup.timer 2>/dev/null || true
    if command -v jq >/dev/null 2>&1; then
        THEME_SILENT=1 "$BIN_HOME/theme-apply.sh" restore
        log_ok "Tema inicial aplicado (${DEFAULT_THEME:-sakura})."
    else
        log_warn "jq no esta disponible todavia; copiando fallbacks de Rofi/Mako hasta instalar fase 02."
        [[ ! -e "$CONFIG_HOME/rofi/theme.rasi" ]] && cp "$AKIT4_REPO_ROOT/config/rofi/theme.rasi" "$CONFIG_HOME/rofi/theme.rasi" || true
        [[ ! -e "$CONFIG_HOME/mako/config" ]] && cp "$AKIT4_REPO_ROOT/config/mako/config" "$CONFIG_HOME/mako/config" || true
    fi
fi

# 6. Clear post-install notes (dual-boot safety, NTFS fstab example, SSH, rollback)
cat <<EOF

===============================================================================
  Siguientes pasos manuales recomendados
===============================================================================
  1. Backup y Rollback:
     Tu copia de seguridad esta en: $BACKUP_DIR
     Para deshacer todos los symlinks y restaurar archivos previos:
       $AKIT4_REPO_ROOT/rollback.sh

  2. Personalizacion local (sin ensuciar Git):
     Edita: $AKIT4_LOCAL_CONF
     Ahi puedes configurar:
       - TINTERO_SERVICE / TINTERO_MODEL_PATH (IA local)
       - HOMELAB_SSH_TARGET / HOMELAB_SNAPSHOT_CMD (requiere ~/.ssh/config + clave SSH)
       - AI_QUOTA_CMD / AI_QUOTA_URL (opcional)
       - WALLPAPER_ROOT (subcarpetas sakura/, cyan/, amber/)

  3. Dual-boot y discos de datos NTFS (IMPORTANTE):
     - NO montes ni modifiques el NVMe de Windows 11 con BitLocker.
     - Si tienes un disco secundario NTFS de datos (sin BitLocker), busca su UUID
       con 'lsblk -f' y añade una linea segura con 'nofail' en /etc/fstab:
       UUID=<TU_UUID_NTFS>  /mnt/datos  ntfs-3g  defaults,nofail,uid=1000,gid=1000,dmask=022,fmask=133  0  0

  4. Starship en tu shell (~/.bashrc o ~/.zshrc):
     Añade:  eval "\$(starship init bash)"   (o zsh / fish)
     Y asegura ~/.local/bin en PATH:  export PATH="\$HOME/.local/bin:\$PATH"
===============================================================================
EOF
