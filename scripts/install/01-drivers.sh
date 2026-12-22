#!/usr/bin/env bash
# =============================================================================
# Stage 01: Drivers, Audio (PipeWire), Bluetooth, NTFS & SSH
# =============================================================================
# NEVER touches disk partitions, Windows EFI entries, or BitLocker volumes.
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=../lib/common.sh
source "$SCRIPT_DIR/../lib/common.sh"

log_stage "Fase 01: Drivers NVIDIA, PipeWire, BlueZ, NTFS y SSH"

# Detect matching kernel headers (CachyOS default + generic Arch fallbacks)
detect_kernel_headers() {
    local headers=()
    if command -v pacman >/dev/null 2>&1; then
        pacman -Qq linux-cachyos >/dev/null 2>&1 && headers+=("linux-cachyos-headers")
        pacman -Qq linux-cachyos-lts >/dev/null 2>&1 && headers+=("linux-cachyos-lts-headers")
        pacman -Qq linux >/dev/null 2>&1 && headers+=("linux-headers")
        pacman -Qq linux-lts >/dev/null 2>&1 && headers+=("linux-lts-headers")
        pacman -Qq linux-zen >/dev/null 2>&1 && headers+=("linux-zen-headers")
    fi
    if (( ${#headers[@]} == 0 )); then
        headers+=("linux-cachyos-headers")
    fi
    printf '%s\n' "${headers[@]}"
}

mapfile -t kernel_headers < <(detect_kernel_headers)
log_info "Cabeceras de kernel detectadas: ${kernel_headers[*]}"

pkgs=(
    "${kernel_headers[@]}"
    nvidia-open-dkms
    nvidia-utils
    lib32-nvidia-utils
    nvidia-settings
    pipewire
    pipewire-alsa
    pipewire-pulse
    pipewire-jack
    wireplumber
    pavucontrol
    bluez
    bluez-utils
    blueman
    ntfs-3g
    openssh
)

install_pkgs "${pkgs[@]}"

# Configure /etc/modprobe.d/nvidia.conf safely with backup
modprobe_file="/etc/modprobe.d/nvidia.conf"
if [[ -f "$modprobe_file" ]]; then
    ts="$(date +%Y%m%d-%H%M%S)"
    log_info "Creando copia de seguridad de $modprobe_file -> ${modprobe_file}.bak.${ts}"
    run_cmd sudo cp -a "$modprobe_file" "${modprobe_file}.bak.${ts}"
fi

log_info "Configurando $modprobe_file (modeset=1 fbdev=1)"
if [[ "$DRY_RUN" == "1" ]]; then
    log_info "[DRY-RUN] Escribiria 'options nvidia_drm modeset=1 fbdev=1' en $modprobe_file"
else
    sudo mkdir -p /etc/modprobe.d
    printf '# Managed by cachyos-dotfiles (stage 01-drivers)\noptions nvidia_drm modeset=1 fbdev=1\n' \
        | sudo tee "$modprobe_file" >/dev/null
fi

# Enable NVIDIA suspend/resume/hibernate + Bluetooth services
for svc in nvidia-suspend.service nvidia-hibernate.service nvidia-resume.service bluetooth.service; do
    log_info "Habilitando servicio systemd: $svc"
    run_cmd sudo systemctl enable "$svc"
done

log_ok "Fase 01 completada (particiones y Windows/BitLocker intactos)."
