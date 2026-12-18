#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source_cpp="$script_dir/noir_crt.cpp"
install_dir="$HOME/.local/lib/noir"
installed_so="$install_dir/noir_crt.so"
installed_abi="$install_dir/noir_crt.abi"
cache_root="$HOME/.cache/noir-crt-build"
state_file="$HOME/.local/state/noir/glass"

log() {
    printf '%s\n' "$*" >&2
}

hyprctl_json_version() {
    hyprctl version -j 2>/dev/null
}

current_abi() {
    local json=""
    if json=$(hyprctl_json_version) && [[ -n $json ]]; then
        python3 - "$json" <<'PY'
import json, sys
data = json.loads(sys.argv[1])
abi = data.get("abiHash", "").strip()
if not abi:
    def mm(v):
        parts = str(v).split(".")
        return ".".join(parts[:2]) if len(parts) >= 2 else str(v)
    abi = (
        f"{data['commit']}"
        f"_aq_{mm(data['buildAquamarine'])}"
        f"_hu_{mm(data['buildHyprutils'])}"
        f"_hg_{mm(data['buildHyprgraphics'])}"
        f"_hc_{mm(data['buildHyprcursor'])}"
        f"_hlg_{mm(data['buildHyprlang'])}"
    )
print(abi)
PY
        return 0
    fi
    return 1
}

hyprland_nvr() {
    if command -v rpm >/dev/null 2>&1; then
        rpm -q hyprland 2>/dev/null || echo "unknown"
    else
        echo "unknown"
    fi
}

is_loaded() {
    hyprctl plugin list 2>/dev/null | grep -q 'Plugin noir-crt '
}

generate_version_header() {
    local out_dir="$1"
    local json
    json=$(hyprctl_json_version) || {
        log "error: Hyprland IPC is required to read exact version metadata"
        return 1
    }
    mkdir -p "$out_dir/src"
    python3 - "$json" "$out_dir/src/version.h" <<'PY'
import json, sys

d = json.loads(sys.argv[1])
out_path = sys.argv[2]

def esc(v):
    return str(v).replace("\\", "\\\\").replace('"', '\\"')

dirty = "dirty" if d.get("dirty") else ""
content = f"""#pragma once

#define HYPRLAND_VERSION     "{esc(d.get('version', ''))}"
#define GIT_COMMIT_HASH      "{esc(d.get('commit', ''))}"
#define GIT_BRANCH           "{esc(d.get('branch', ''))}"
#define GIT_DIRTY            "{dirty}"
#define GIT_COMMIT_MESSAGE   "{esc(d.get('commit_message', 'unknown'))}"
#define GIT_COMMIT_DATE      "{esc(d.get('commit_date', ''))}"
#define GIT_TAG              "{esc(d.get('tag', ''))}"
#define GIT_COMMITS          "{esc(d.get('commits', '0'))}"

#define AQUAMARINE_VERSION   "{esc(d.get('buildAquamarine', ''))}"
#define HYPRUTILS_VERSION    "{esc(d.get('buildHyprutils', ''))}"
#define HYPRGRAPHICS_VERSION "{esc(d.get('buildHyprgraphics', ''))}"
#define HYPRCURSOR_VERSION   "{esc(d.get('buildHyprcursor', ''))}"
#define HYPRLANG_VERSION     "{esc(d.get('buildHyprlang', ''))}"
"""
with open(out_path, "w", encoding="utf-8") as f:
    f.write(content)
PY
}

prepare_headers() {
    local nvr="$1"
    local build_dir="$cache_root/$nvr"
    local srpm_dir="$build_dir/srpm"
    local dbg_dir="$build_dir/debugsource"
    mkdir -p "$srpm_dir" "$dbg_dir"

    if [[ ! -d $srpm_dir/Hyprland-0.57.2 ]] && ! compgen -G "$srpm_dir/Hyprland-*" >/dev/null; then
        log "Downloading matching Fedora source/debug headers for $nvr into $build_dir (no root needed)..."
        if ! compgen -G "$srpm_dir/hyprland-*.src.rpm" >/dev/null; then
            dnf download --source --destdir "$srpm_dir" "$nvr" >/dev/null
        fi
        if ! compgen -G "$srpm_dir/hyprland-debugsource-*.rpm" >/dev/null; then
            dnf download --destdir "$srpm_dir" "hyprland-debugsource-${nvr#hyprland-}" >/dev/null || \
                dnf download --destdir "$srpm_dir" hyprland-debugsource >/dev/null
        fi
        if ! compgen -G "$srpm_dir/libinput-devel-*.rpm" >/dev/null; then
            dnf download --destdir "$srpm_dir" libinput-devel >/dev/null
        fi
        if ! compgen -G "$srpm_dir/glslang-devel-*.rpm" >/dev/null; then
            dnf download --destdir "$srpm_dir" glslang-devel >/dev/null
        fi

        local rpm
        for rpm in "$srpm_dir"/hyprland-*.src.rpm; do
            [[ -f $rpm ]] && (cd "$srpm_dir" && rpm2cpio "$rpm" | cpio -idmu --quiet)
        done
        for rpm in "$srpm_dir"/libinput-devel-*.rpm "$srpm_dir"/glslang-devel-*.rpm; do
            [[ -f $rpm ]] && (cd "$srpm_dir" && rpm2cpio "$rpm" | cpio -idmu --quiet)
        done
        for rpm in "$srpm_dir"/hyprland-debugsource-*.rpm; do
            [[ -f $rpm ]] && (cd "$dbg_dir" && rpm2cpio "$rpm" | cpio -idmu --quiet)
        done

        local archive
        for archive in "$srpm_dir"/*.tar.gz "$srpm_dir"/*.tar.xz; do
            [[ -f $archive ]] || continue
            case ${archive##*/} in
                Hyprland-*|hyprland-*|aquamarine-*|hyprutils-*|hyprgraphics-*|hyprcursor-*|hyprlang-*|hyprwire-*|glaze-*|lua-*)
                    tar -xf "$archive" -C "$srpm_dir"
                    ;;
            esac
        done
    fi

    # Normalize lowercase/uppercase Hyprland tarball directory name if needed.
    if ! compgen -G "$srpm_dir/Hyprland-*" >/dev/null && compgen -G "$srpm_dir/hyprland-*" >/dev/null; then
        local first_src
        first_src=$(compgen -G "$srpm_dir/hyprland-*" | head -n1)
        if [[ -d $first_src ]]; then
            ln -sfn "${first_src##*/}" "$srpm_dir/Hyprland-src"
        fi
    fi
}

cmd_build() {
    local force="${1:-0}"
    local abi nvr build_dir out_so out_abi
    abi=$(current_abi) || {
        log "error: could not query Hyprland ABI via hyprctl version -j"
        return 1
    }
    nvr=$(hyprland_nvr)
    build_dir="$cache_root/$nvr"
    out_so="$build_dir/noir_crt.so"
    out_abi="$build_dir/noir_crt.abi"

    if [[ $force -eq 0 && -f $out_so && -f $out_abi && $(<"$out_abi") == "$abi" && $out_so -nt $source_cpp ]]; then
        printf '%s\n' "$out_so"
        return 0
    fi

    prepare_headers "$nvr"

    local srpm_dir="$build_dir/srpm"
    local dbg_dir="$build_dir/debugsource"
    local hl_root src_root
    hl_root=$(find "$srpm_dir" -maxdepth 1 -mindepth 1 \( -name 'Hyprland-*' -o -name 'hyprland-*' \) -type d | sort -V | tail -n1)
    src_root=$(find "$dbg_dir/usr/src/debug" -maxdepth 1 -mindepth 1 -name 'hyprland-*' -type d 2>/dev/null | sort -V | tail -n1 || true)

    if [[ -z $hl_root ]]; then
        log "error: missing extracted Hyprland source headers in $srpm_dir"
        return 1
    fi

    local gen_dir="$build_dir/generated"
    if [[ -n $src_root && -f $src_root/src/version.h ]]; then
        rm -rf "$gen_dir"
    else
        generate_version_header "$gen_dir"
    fi

    local -a cxxflags=(
        -std=c++23 -fno-access-control -shared -fPIC -O2 -Wall -Wextra -Wno-unused-parameter -Wno-missing-field-initializers
        "-I$hl_root" "-I$hl_root/src"
    )
    if [[ -d $gen_dir ]]; then
        cxxflags+=("-I$gen_dir" "-I$gen_dir/src")
    fi
    if [[ -n $src_root ]]; then
        cxxflags+=("-I$src_root" "-I$src_root/src" "-I$src_root/protocols")
    fi

    local sub
    for pattern in 'hyprutils-*' 'aquamarine-*' 'hyprgraphics-*' 'hyprcursor-*' 'hyprlang-*' 'hyprwire-*' 'glaze-*'; do
        sub=$(find "$srpm_dir" -maxdepth 1 -mindepth 1 -name "$pattern" -type d | sort -V | tail -n1 || true)
        [[ -n $sub && -d $sub/include ]] && cxxflags+=("-I$sub/include")
    done
    sub=$(find "$srpm_dir" -maxdepth 1 -mindepth 1 -name 'lua-*' -type d | sort -V | tail -n1 || true)
    [[ -n $sub && -d $sub/src ]] && cxxflags+=("-I$sub/src")
    [[ -d $srpm_dir/usr/include ]] && cxxflags+=("-I$srpm_dir/usr/include")
    if [[ -n $src_root && -d $src_root/vendor/include ]]; then
        cxxflags+=("-I$src_root/vendor/include")
    fi

    # shellcheck disable=SC2207
    cxxflags+=($(pkg-config --cflags pixman-1 libdrm wayland-server egl glesv2 cairo pango xkbcommon))

    local tmp_so="$out_so.tmp"
    log "Building noir_crt.so for $nvr ($abi)..."
    g++ "${cxxflags[@]}" "$source_cpp" -lGLESv2 -lwayland-server -o "$tmp_so" || return 1
    mv "$tmp_so" "$out_so" || return 1
    printf '%s\n' "$abi" > "$out_abi"
    printf '%s\n' "$out_so"
}

cmd_install() {
    local force="${1:-0}"
    local built_so built_abi
    built_so=$(cmd_build "$force") || return 1
    built_abi="${built_so%.so}.abi"
    mkdir -p "$install_dir"
    install -m 0755 "$built_so" "$installed_so"
    install -m 0644 "$built_abi" "$installed_abi"
    log "Installed $installed_so (ABI $(<"$installed_abi"))"
}

cmd_load() {
    if [[ ! -r $installed_so || ! -r $installed_abi ]]; then
        log "noir-crt not installed at $installed_so; skipping load (fallback active)"
        return 0
    fi
    local live_abi built_abi
    live_abi=$(current_abi) || {
        log "noir-crt: cannot query live Hyprland ABI; skipping load"
        return 0
    }
    built_abi=$(<"$installed_abi")
    if [[ $live_abi != "$built_abi" ]]; then
        log "noir-crt ABI mismatch (installed=$built_abi, live=$live_abi); skipping load — run: bash ~/NOIR/grace/crt-plugin/manage.sh rebuild"
        return 0
    fi
    if is_loaded; then
        return 0
    fi
    if ! hyprctl plugin load "$installed_so" >/dev/null; then
        log "noir-crt: hyprctl plugin load failed; continuing cleanly without CRT curvature"
        return 0
    fi
}

cmd_unload() {
    if is_loaded; then
        hyprctl noir-crt off >/dev/null 2>&1 || true
        hyprctl plugin unload "$installed_so" >/dev/null 2>&1 || true
    fi
}

cmd_rebuild() {
    # Compile before unloading the running renderer. Its off command saves
    # "off", so preserve the user's preference across the handoff.
    cmd_build 1 >/dev/null || return 1
    local was_loaded=0 saved=off
    if [[ -r $state_file ]]; then saved=$(<"$state_file"); fi
    if is_loaded; then
        was_loaded=1
        cmd_unload
        if [[ $saved == on ]]; then printf 'on\n' > "$state_file"; fi
    fi
    cmd_install 0
    if [[ $was_loaded -eq 1 ]]; then
        cmd_load
    fi
}

cmd_uninstall() {
    cmd_unload
    rm -f "$installed_so" "$installed_abi"
    if [[ -f $state_file ]]; then
        mkdir -p "$(dirname "$state_file")"
        printf 'off\n' > "$state_file.tmp"
        mv "$state_file.tmp" "$state_file"
    fi
    hyprctl eval 'hl.config({ decoration = { screen_shader = "" } })' >/dev/null 2>&1 || true
    log "Uninstalled noir_crt plugin and cleared screen_shader"
}

cmd_status() {
    local live_abi="unavailable"
    live_abi=$(current_abi 2>/dev/null || echo "unavailable")
    local inst_abi="none"
    [[ -r $installed_abi ]] && inst_abi=$(<"$installed_abi")
    local compat="no"
    [[ $live_abi != "unavailable" && $inst_abi == "$live_abi" ]] && compat="yes"
    local loaded="no"
    is_loaded && loaded="yes"
    printf 'installed=%s\n' "$([[ -r $installed_so ]] && echo yes || echo no)"
    printf 'installed_path=%s\n' "$installed_so"
    printf 'installed_abi=%s\n' "$inst_abi"
    printf 'live_abi=%s\n' "$live_abi"
    printf 'abi_match=%s\n' "$compat"
    printf 'loaded=%s\n' "$loaded"
    if [[ $loaded == yes ]]; then
        hyprctl noir-crt status
    fi
}

case "${1:-}" in
    build)     cmd_build 0 ;;
    install)   cmd_install 0 ;;
    rebuild)   cmd_rebuild ;;
    load)      cmd_load ;;
    unload)    cmd_unload ;;
    uninstall) cmd_uninstall ;;
    status)    cmd_status ;;
    *)
        log "usage: $0 {build|install|rebuild|load|unload|uninstall|status}"
        exit 2
        ;;
esac

case "$1" in
    load|rebuild|unload|uninstall) bash "$script_dir/../control" cursor ;;
esac
