#!/usr/bin/env bash
# =============================================================================
# Stage 06 (Optional / Hidden): Private Ecosystem Overlay via .env
# Configures Syncthing/Cerebro, SMB3 homelab automounts + symlinks, SSH,
# Tailscale, Wake-on-LAN, and Local AI (Pi / Tintero / Orca runtime).
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=../lib/common.sh
source "$SCRIPT_DIR/../lib/common.sh"

ENV_FILE="${PRIVATE_ENV_FILE:-}"
DRY_RUN="${DRY_RUN:-0}"

while (( $# > 0 )); do
    case "$1" in
        --env)
            ENV_FILE="${2:-}"
            shift
            ;;
        --env=*)
            ENV_FILE="${1#--env=}"
            ;;
        --dry-run)
            DRY_RUN=1
            ;;
        -h|--help)
            echo "Uso: $0 --env <archivo.env> [--dry-run]"
            exit 0
            ;;
        *)
            log_err "Opcion desconocida: $1"
            exit 1
            ;;
    esac
    shift
done

if [[ -z "$ENV_FILE" || ! -f "$ENV_FILE" ]]; then
    log_err "Archivo .env privado no encontrado: '${ENV_FILE:-<vacio>}'"
    log_info "Copia .env.private.example a ~/.config/akit4-private.env (chmod 600) y rellenalo."
    exit 1
fi

# Warn if permissions are too open
if [[ "$(stat -c '%a' "$ENV_FILE" 2>/dev/null || echo 600)" != "600" ]]; then
    log_warn "Recomendado restringir permisos: chmod 600 '$ENV_FILE'"
fi

# shellcheck disable=SC1090
source "$ENV_FILE"

log_stage "Fase 06 (Privada): Ecosistema Cerebro, Samba, SSH, Tailscale, WoL e IA Local"

ENABLE_SYNCTHING="${ENABLE_SYNCTHING:-0}"
CEREBRO_DIR="${CEREBRO_DIR:-$HOME/Cerebro}"
SMB_HOST="${SMB_HOST:-}"
SMB_USER="${SMB_USER:-}"
SMB_MOUNT_ROOT="${SMB_MOUNT_ROOT:-$HOME/Red/homelab}"
SMB_SHARES="${SMB_SHARES:-}"
SMB_SYMLINKS="${SMB_SYMLINKS:-}"
ENABLE_SSHD="${ENABLE_SSHD:-0}"
HOMELAB_SSH_ALIAS="${HOMELAB_SSH_ALIAS:-homelab}"
HOMELAB_SSH_HOST="${HOMELAB_SSH_HOST:-}"
HOMELAB_SSH_USER="${HOMELAB_SSH_USER:-}"
AUTHORIZED_SSH_PUBKEY="${AUTHORIZED_SSH_PUBKEY:-}"
ENABLE_TAILSCALE="${ENABLE_TAILSCALE:-0}"
ENABLE_WOL="${ENABLE_WOL:-0}"
WOL_IFACE="${WOL_IFACE:-}"
ENABLE_LOCAL_AI_SERVICES="${ENABLE_LOCAL_AI_SERVICES:-0}"
TINTERO_URL="${TINTERO_URL:-http://127.0.0.1:8085/v1}"
TINTERO_MODEL="${TINTERO_MODEL:-qwen4-cyber}"
ENABLE_PI_AGENT="${ENABLE_PI_AGENT:-0}"
ENABLE_ORCA_RUNTIME="${ENABLE_ORCA_RUNTIME:-0}"

USER_NAME="$(id -un)"
USER_UID="$(id -u)"
USER_GID="$(id -g)"

# -----------------------------------------------------------------------------
# 1. Syncthing + Cerebro
# -----------------------------------------------------------------------------
if [[ "$ENABLE_SYNCTHING" == "1" ]]; then
    log_info "Configurando Syncthing + Cerebro en $CEREBRO_DIR..."
    install_pkgs syncthing
    if [[ "$DRY_RUN" == "1" ]]; then
        log_info "[DRY-RUN] mkdir -p '$CEREBRO_DIR' && systemctl --user enable --now syncthing.service"
    else
        mkdir -p "$CEREBRO_DIR"
        sudo loginctl enable-linger "$USER_NAME" 2>/dev/null || true
        systemctl --user enable --now syncthing.service || true
        if command -v syncthing >/dev/null 2>&1; then
            log_ok "Syncthing activo. Device ID: $(syncthing device-id 2>/dev/null || echo 'pendiente')"
        fi
        # Ensure Cerebro reading rule exists for Pi & agy
        mkdir -p "$HOME/.pi/agent" "$HOME/.gemini"
        if [[ ! -f "$HOME/.pi/agent/AGENTS.md" ]]; then
            cat > "$HOME/.pi/agent/AGENTS.md" <<EOF
# Protocolo de lectura de Cerebro
Antes de responder sobre infraestructura, proyectos, homelab o dotfiles:
1. Lee primero $CEREBRO_DIR/wiki/hot.md.
2. Consulta $CEREBRO_DIR/wiki/index.md.
3. Abre unicamente las paginas wiki necesarias.
4. Nunca guardes secretos, tokens, contraseñas ni IPs privadas en Git ni en Cerebro.
EOF
        fi
    fi
fi

# -----------------------------------------------------------------------------
# 2. Homelab Samba (SMB3 + x-systemd.automount + Thunar bookmarks + symlinks)
# -----------------------------------------------------------------------------
if [[ -n "$SMB_HOST" && -n "$SMB_SHARES" ]]; then
    log_info "Configurando montajes SMB3 desde //$SMB_HOST..."
    install_pkgs cifs-utils
    CRED_FILE="$HOME/.smbcredentials"

    if [[ "$DRY_RUN" == "1" ]]; then
        log_info "[DRY-RUN] Configuraria $CRED_FILE (600), backup /etc/fstab y montajes: $SMB_SHARES"
    else
        if [[ ! -f "$CRED_FILE" ]]; then
            local_user="$SMB_USER"
            if [[ -z "$local_user" ]]; then
                read -r -p "Usuario Samba para $SMB_HOST: " local_user < /dev/tty
            fi
            read -r -s -p "Contraseña Samba para $local_user@$SMB_HOST: " smb_pass < /dev/tty
            echo ""
            umask 077
            printf 'username=%s\npassword=%s\n' "$local_user" "$smb_pass" > "$CRED_FILE"
            chmod 600 "$CRED_FILE"
            log_ok "Credenciales guardadas en $CRED_FILE (chmod 600)."
        else
            log_info "Conservando $CRED_FILE existente."
        fi

        ts="$(date +%Y%m%d-%H%M%S)"
        sudo cp -a /etc/fstab "/etc/fstab.bak.${ts}"
        mkdir -p "$SMB_MOUNT_ROOT" "$HOME/.config/gtk-3.0"
        touch "$HOME/.config/gtk-3.0/bookmarks"

        for entry in $SMB_SHARES; do
            share="${entry%%:*}"
            mode="${entry#*:}"
            [[ "$mode" != "ro" && "$mode" != "rw" ]] && mode="ro"
            target="$SMB_MOUNT_ROOT/$share"
            mkdir -p "$target"
            if ! grep -qF "$target" /etc/fstab; then
                printf '//%s/%s\t%s\tcifs\tcredentials=%s,vers=3.0,%s,uid=%s,gid=%s,iocharset=utf8,nofail,_netdev,x-systemd.automount,x-systemd.idle-timeout=300\t0 0\n' \
                    "$SMB_HOST" "$share" "$target" "$CRED_FILE" "$mode" "$USER_UID" "$USER_GID" \
                    | sudo tee -a /etc/fstab >/dev/null
                log_ok "Añadido a /etc/fstab: //$SMB_HOST/$share -> $target ($mode)"
            fi
            bm="file://$target Homelab $share"
            grep -qF "file://$target" "$HOME/.config/gtk-3.0/bookmarks" || echo "$bm" >> "$HOME/.config/gtk-3.0/bookmarks"
        done

        sudo systemctl daemon-reload
        for entry in $SMB_SHARES; do
            share="${entry%%:*}"
            unit="$(systemd-escape --path --suffix=automount "$SMB_MOUNT_ROOT/$share")"
            sudo systemctl start "$unit" 2>/dev/null || true
        done

        for pair in $SMB_SYMLINKS; do
            link_name="${pair%%:*}"
            rel_sub="${pair#*:}"
            dst="$HOME/$link_name"
            src="$SMB_MOUNT_ROOT/$rel_sub"
            if [[ ! -e "$dst" && ! -L "$dst" ]]; then
                ln -s "$src" "$dst"
                log_ok "Enlace creado: ~/$link_name -> $src"
            fi
        done
    fi
fi

# -----------------------------------------------------------------------------
# 3. SSH (sshd + authorized_keys + ~/.ssh/config alias)
# -----------------------------------------------------------------------------
if [[ "$ENABLE_SSHD" == "1" ]]; then
    log_info "Configurando OpenSSH..."
    install_pkgs openssh
    if [[ "$DRY_RUN" == "1" ]]; then
        log_info "[DRY-RUN] sudo systemctl enable --now sshd"
    else
        sudo systemctl enable --now sshd
        mkdir -p "$HOME/.ssh"
        chmod 700 "$HOME/.ssh"
        if [[ -n "$AUTHORIZED_SSH_PUBKEY" ]]; then
            touch "$HOME/.ssh/authorized_keys"
            chmod 600 "$HOME/.ssh/authorized_keys"
            if ! grep -qF "$AUTHORIZED_SSH_PUBKEY" "$HOME/.ssh/authorized_keys"; then
                echo "$AUTHORIZED_SSH_PUBKEY" >> "$HOME/.ssh/authorized_keys"
                log_ok "Clave SSH autorizada añadida a ~/.ssh/authorized_keys"
            fi
        fi
        if [[ -n "$HOMELAB_SSH_HOST" && -n "$HOMELAB_SSH_USER" ]]; then
            touch "$HOME/.ssh/config"
            chmod 600 "$HOME/.ssh/config"
            if ! grep -qE "^Host[[:space:]]+${HOMELAB_SSH_ALIAS}\$" "$HOME/.ssh/config"; then
                cat >> "$HOME/.ssh/config" <<EOF

Host $HOMELAB_SSH_ALIAS
    HostName $HOMELAB_SSH_HOST
    User $HOMELAB_SSH_USER
    ServerAliveInterval 60
EOF
                log_ok "Alias SSH '$HOMELAB_SSH_ALIAS' añadido a ~/.ssh/config"
            fi
        fi
    fi
fi

# -----------------------------------------------------------------------------
# 4. Tailscale & Wake-on-LAN
# -----------------------------------------------------------------------------
if [[ "$ENABLE_TAILSCALE" == "1" ]]; then
    log_info "Configurando Tailscale..."
    install_pkgs tailscale
    if [[ "$DRY_RUN" == "1" ]]; then
        log_info "[DRY-RUN] sudo systemctl enable --now tailscaled"
    else
        sudo systemctl enable --now tailscaled
        log_info "Recuerda ejecutar 'sudo tailscale up' si este equipo aun no esta unido a tu tailnet."
    fi
fi

if [[ "$ENABLE_WOL" == "1" ]]; then
    log_info "Configurando Wake-on-LAN (magic)..."
    install_pkgs ethtool
    if [[ "$DRY_RUN" == "1" ]]; then
        log_info "[DRY-RUN] Activaria WoL magic en NetworkManager (${WOL_IFACE:-auto})"
    else
        iface="$WOL_IFACE"
        if [[ -z "$iface" ]]; then
            iface="$(nmcli -t -f DEVICE,TYPE device status 2>/dev/null | awk -F: '$2=="ethernet"{print $1; exit}' || true)"
        fi
        if [[ -n "$iface" ]]; then
            conn="$(nmcli -t -f NAME,DEVICE con show --active 2>/dev/null | awk -F: -v d="$iface" '$2==d{print $1; exit}' || true)"
            [[ -n "$conn" ]] && sudo nmcli con mod "$conn" 802-3-ethernet.wake-on-lan magic || true
            sudo ethtool -s "$iface" wol g 2>/dev/null || true
            log_ok "Wake-on-LAN activado en $iface (${conn:-sin perfil NM activo})."
        else
            log_warn "No se detecto interfaz Ethernet para WoL."
        fi
    fi
fi

# -----------------------------------------------------------------------------
# 5. Local AI (Pi agent + Tintero / Orca user services)
# -----------------------------------------------------------------------------
if [[ "$ENABLE_PI_AGENT" == "1" ]]; then
    log_info "Configurando Pi coding agent contra $TINTERO_URL ($TINTERO_MODEL)..."
    if [[ "$DRY_RUN" == "1" ]]; then
        log_info "[DRY-RUN] Configuraria ~/.pi/agent/settings.json y models.json"
    else
        mkdir -p "$HOME/.pi/agent"
        if [[ ! -f "$HOME/.pi/agent/settings.json" ]]; then
            printf '{\n  "defaultProvider": "tintero",\n  "defaultModel": "%s"\n}\n' "$TINTERO_MODEL" > "$HOME/.pi/agent/settings.json"
        fi
        if [[ ! -f "$HOME/.pi/agent/models.json" ]]; then
            cat > "$HOME/.pi/agent/models.json" <<EOF
{
  "providers": {
    "tintero": {
      "baseUrl": "$TINTERO_URL",
      "apiKey": "local",
      "api": "openai-completions",
      "models": [
        {
          "id": "$TINTERO_MODEL",
          "name": "Qwen4 35B A3B Cyber (Tintero)",
          "reasoning": true,
          "input": ["text"],
          "contextWindow": 65536,
          "maxTokens": 24576
        }
      ]
    }
  }
}
EOF
            log_ok "Configurado ~/.pi/agent/models.json"
        fi
    fi
fi

if [[ "$ENABLE_LOCAL_AI_SERVICES" == "1" ]]; then
    if [[ "$DRY_RUN" == "1" ]]; then
        log_info "[DRY-RUN] Habilitaria linger, tintero.service y orca-runtime.service si existen."
    else
        sudo loginctl enable-linger "$USER_NAME" 2>/dev/null || true
        [[ -f "$HOME/.config/systemd/user/tintero.service" ]] && systemctl --user enable --now tintero.service || true
        if [[ "$ENABLE_ORCA_RUNTIME" == "1" && -f "$HOME/.config/systemd/user/orca-runtime.service" ]]; then
            systemctl --user enable --now orca-runtime.service || true
        fi
    fi
fi

log_ok "Fase 06 (Ecosistema privado) completada."
