#!/usr/bin/env bash
# =============================================================================
# Stage 04: Lean Native CTF Toolkit (Curated for 223 GB SSD — NO BlackArch dump)
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# shellcheck source=../lib/common.sh
source "$SCRIPT_DIR/../lib/common.sh"

log_stage "Fase 04: Kit CTF nativo (ligero)"

# Ensure AUR helper is ready before AUR CTF packages (burpsuite, impacket, enum4linux-ng, seclists)
ensure_aur_helper || log_warn "Continuando sin helper AUR; paquetes exclusivamente AUR pueden omitirse."

core_ctf_pkgs=(
    nmap
    ffuf
    gobuster
    feroxbuster
    sqlmap
    metasploit
    john
    hashcat
    hydra
    wireshark-qt
    tcpdump
    openbsd-netcat
    socat
    binwalk
    radare2
    gdb
    curl
)

install_pkgs "${core_ctf_pkgs[@]}"

# Burp Suite (repo or AUR)
install_pkg_optional burpsuite

# Impacket (official python-impacket or AUR impacket)
if command -v pacman >/dev/null 2>&1 && pacman -Si python-impacket >/dev/null 2>&1; then
    install_pkgs python-impacket
else
    install_pkg_optional impacket
fi

# enum4linux-ng (best-effort AUR or pipx fallback)
if command -v pacman >/dev/null 2>&1 && pacman -Si enum4linux-ng >/dev/null 2>&1; then
    install_pkgs enum4linux-ng
elif [[ -n "$(detect_aur_helper)" || "$DRY_RUN" == "1" ]]; then
    install_pkg_optional enum4linux-ng
elif command -v pipx >/dev/null 2>&1; then
    log_info "Instalando enum4linux-ng via pipx..."
    run_cmd pipx install git+https://github.com/cddmp/enum4linux-ng.git || log_warn "No se pudo instalar enum4linux-ng via pipx"
else
    log_warn "Omitiendo enum4linux-ng (instala python-pipx o un helper AUR para instalarlo)."
fi

# Optional SecLists (~1 GB) only when explicitly requested
if [[ "${WITH_SECLISTS:-0}" == "1" ]]; then
    log_info "Instalando seclists (--with-seclists)..."
    install_pkg_optional seclists
else
    log_info "SecLists omitido para ahorrar espacio en SSD (usa --with-seclists si lo necesitas)."
fi

# Add current user to wireshark group for rootless packet capture
if getent group wireshark >/dev/null 2>&1; then
    if id -nG "$USER" | tr ' ' '\n' | grep -qx wireshark; then
        log_ok "El usuario $USER ya pertenece al grupo wireshark."
    else
        log_info "Añadiendo usuario $USER al grupo wireshark..."
        run_cmd sudo usermod -aG wireshark "$USER"
        log_warn "Aviso: cierra sesion y vuelve a entrar para que el grupo 'wireshark' surta efecto."
    fi
fi

log_ok "Fase 04 completada."
