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

# Detect matching kernel headers by inspecting the running kernel (pkgbase + uname -r)
# plus any additional installed kernels so DKMS never mismatches on vanilla Arch or CachyOS.
detect_kernel_headers() {
    local running_kernel pkgbase k
    local -A seen=()
    local headers=()

    add_header() {
        local candidate="$1"
        [[ -z "$candidate" || -n "${seen[$candidate]:-}" ]] && return 0
        if command -v pacman >/dev/null 2>&1; then
            if pacman -Si "$candidate" >/dev/null 2>&1; then
                seen["$candidate"]=1
                headers+=("$candidate")
            fi
        else
            seen["$candidate"]=1
            headers+=("$candidate")
        fi
    }

    running_kernel="$(uname -r 2>/dev/null || true)"

    # 1. Exact pkgbase of currently running kernel (standard on Arch & CachyOS)
    if [[ -n "$running_kernel" && -r "/usr/lib/modules/${running_kernel}/pkgbase" ]]; then
        pkgbase="$(tr -d '[:space:]' < "/usr/lib/modules/${running_kernel}/pkgbase")"
        [[ -n "$pkgbase" ]] && add_header "${pkgbase}-headers"
    fi

    # 2. Match running kernel release string via uname -r
    case "$running_kernel" in
        *cachyos-lts*) add_header "linux-cachyos-lts-headers" ;;
        *cachyos*)     add_header "linux-cachyos-headers" ;;
        *zen*)         add_header "linux-zen-headers" ;;
        *hardened*)    add_header "linux-hardened-headers" ;;
        *lts*)         add_header "linux-lts-headers" ;;
        *arch*)        add_header "linux-headers" ;;
    esac

    # 3. Also cover any other installed kernels so DKMS builds cleanly for all boot entries
    if command -v pacman >/dev/null 2>&1; then
        for k in linux-cachyos linux-cachyos-lts linux linux-lts linux-zen linux-hardened; do
            if pacman -Qq "$k" >/dev/null 2>&1; then
                add_header "${k}-headers"
            fi
        done
    fi

    # 4. Safe fallback (e.g. dry-run outside Arch/CachyOS)
    if (( ${#headers[@]} == 0 )); then
        if [[ "$running_kernel" == *cachyos* ]]; then
            headers+=("linux-cachyos-headers")
        else
            headers+=("linux-headers")
        fi
    fi

    printf '%s\n' "${headers[@]}"
}

mapfile -t kernel_headers < <(detect_kernel_headers)
log_info "Kernel activo: $(uname -r 2>/dev/null || echo 'desconocido')"
log_info "Cabeceras de kernel detectadas: ${kernel_headers[*]}"

pkgs=(
    "${kernel_headers[@]}"
    nvidia-open-dkms
    nvidia-utils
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

# lib32-nvidia-utils requires [multilib] (enabled on CachyOS, optional on minimal Arch)
if ! command -v pacman >/dev/null 2>&1 || pacman -Si lib32-nvidia-utils >/dev/null 2>&1; then
    pkgs+=(lib32-nvidia-utils)
else
    log_warn "Repositorio [multilib] no habilitado; omitiendo lib32-nvidia-utils (habilita [multilib] en /etc/pacman.conf si usas Steam/32-bit)."
fi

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

# Enable NVIDIA power management, Bluetooth & NetworkManager cleanly if installed
for svc in nvidia-suspend.service nvidia-hibernate.service nvidia-resume.service bluetooth.service NetworkManager.service; do
    enable_service_if_installed "$svc"
done

log_ok "Fase 01 completada (particiones y Windows/BitLocker intactos)."
