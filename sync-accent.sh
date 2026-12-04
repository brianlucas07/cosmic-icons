#!/usr/bin/env bash
set -e

THEME_DIR="${THEME_DIR:-$HOME/.local/share/icons/COSMIC-Brian-Theme}"
STATE_FILE="$THEME_DIR/.last-accent"
STOP1="#38bdf8"
STOP2="#0284c7"
STOP3="#014d74"
STOP4="#8ad8fb"

resolve_cosmic_accent() {
    local mode="Dark"
    local mode_file="$HOME/.config/cosmic/com.system76.CosmicTheme.Mode/v1/is_dark"
    if [ -f "$mode_file" ] && grep -q "false" "$mode_file"; then
        mode="Light"
    fi
    local accent_file="$HOME/.config/cosmic/com.system76.CosmicTheme.${mode}/v2/accent"
    [ -f "$accent_file" ] || return 1

    local base hover
    base=$(sed -n 's/.*base: *"\(#[0-9A-Fa-f]\{6\}\).*/\1/p' "$accent_file" | head -n 1)
    hover=$(sed -n 's/.*pressed: *"\(#[0-9A-Fa-f]\{6\}\).*/\1/p' "$accent_file" | head -n 1)
    [ -n "$base" ] && [ -n "$hover" ] || return 1
    STOP1="$base"
    STOP2="$hover"
}

resolve_gnome_accent() {
    command -v gsettings &>/dev/null || return 1
    local color
    color=$(gsettings get org.gnome.desktop.interface accent-color 2>/dev/null | tr -d "'")
    case "$color" in
        blue)   STOP1="#38bdf8"; STOP2="#0284c7" ;;
        teal)   STOP1="#2dd4bf"; STOP2="#0d9488" ;;
        green)  STOP1="#4ade80"; STOP2="#16a34a" ;;
        yellow) STOP1="#facc15"; STOP2="#ca8a04" ;;
        orange) STOP1="#fb923c"; STOP2="#ea580c" ;;
        red)    STOP1="#f87171"; STOP2="#dc2626" ;;
        pink)   STOP1="#f472b6"; STOP2="#db2777" ;;
        purple) STOP1="#c084fc"; STOP2="#7e22ce" ;;
        slate)  STOP1="#94a3b8"; STOP2="#475569" ;;
        *)      return 1 ;;
    esac
}

derive_accent_shades() {
    local h2="${STOP2#\#}"
    local r2=$((16#${h2:0:2})) g2=$((16#${h2:2:2})) b2=$((16#${h2:4:2}))
    STOP3=$(printf "#%02x%02x%02x" $((r2 * 58 / 100)) $((g2 * 58 / 100)) $((b2 * 58 / 100)))

    local h1="${STOP1#\#}"
    local r1=$((16#${h1:0:2})) g1=$((16#${h1:2:2})) b1=$((16#${h1:4:2}))
    STOP4=$(printf "#%02x%02x%02x" $(((r1 * 55 + 255 * 45) / 100)) $(((g1 * 55 + 255 * 45) / 100)) $(((b1 * 55 + 255 * 45) / 100)))
}

detect_accent_colors() {
    if [[ "${XDG_CURRENT_DESKTOP:-}" == *"COSMIC"* ]]; then
        resolve_cosmic_accent || resolve_gnome_accent || true
    elif [[ "${XDG_CURRENT_DESKTOP:-}" == *"GNOME"* ]]; then
        resolve_gnome_accent || resolve_cosmic_accent || true
    else
        resolve_cosmic_accent || resolve_gnome_accent || true
    fi
    derive_accent_shades
}

update_svg_back_folder() {
    local file="$1"
    [ -f "$file" ] || return 0
    sed -i '/id="back-folder"/,/<\/linearGradient>/{
        s/offset="0%" stop-color="#[0-9A-Fa-f]\{6\}"/offset="0%" stop-color="'"$STOP1"'"/
        s/offset="100%" stop-color="#[0-9A-Fa-f]\{6\}"/offset="100%" stop-color="'"$STOP2"'"/
    }' "$file"
}

update_svg_accent_tags() {
    local file="$1"
    [ -f "$file" ] || return 0
    sed -i -E \
        -e '/data-accent="1"/s/(stop-color|stroke|fill|flood-color)="#[0-9A-Fa-f]{6}"/\1="'"$STOP1"'"/g' \
        -e '/data-accent="2"/s/(stop-color|stroke|fill|flood-color)="#[0-9A-Fa-f]{6}"/\1="'"$STOP2"'"/g' \
        -e '/data-accent="3"/s/(stop-color|stroke|fill|flood-color)="#[0-9A-Fa-f]{6}"/\1="'"$STOP3"'"/g' \
        -e '/data-accent="4"/s/(stop-color|stroke|fill|flood-color)="#[0-9A-Fa-f]{6}"/\1="'"$STOP4"'"/g' \
        -e '/data-accent-fill="1"/s/fill="#[0-9A-Fa-f]{6}"/fill="'"$STOP1"'"/g' \
        -e '/data-accent-fill="2"/s/fill="#[0-9A-Fa-f]{6}"/fill="'"$STOP2"'"/g' \
        -e '/data-accent-fill="3"/s/fill="#[0-9A-Fa-f]{6}"/fill="'"$STOP3"'"/g' \
        -e '/data-accent-fill="4"/s/fill="#[0-9A-Fa-f]{6}"/fill="'"$STOP4"'"/g' \
        -e '/data-accent-stroke="1"/s/stroke="#[0-9A-Fa-f]{6}"/stroke="'"$STOP1"'"/g' \
        -e '/data-accent-stroke="2"/s/stroke="#[0-9A-Fa-f]{6}"/stroke="'"$STOP2"'"/g' \
        -e '/data-accent-stroke="4"/s/stroke="#[0-9A-Fa-f]{6}"/stroke="'"$STOP4"'"/g' \
        "$file"
}

reload_desktop_caches() {
    for proc in cosmic-files cosmic-app-list cosmic-app-library cosmic-launcher cosmic-panel; do
        if pgrep -x "$proc" >/dev/null 2>&1; then
            killall "$proc" 2>/dev/null || true
        fi
    done
}

apply_theme_accent() {
    [ -d "$THEME_DIR/scalable" ] || exit 0
    detect_accent_colors

    local current_pair="${STOP1}:${STOP2}"
    if [ "${1:-}" != "--force" ] && [ -f "$STATE_FILE" ] && [ "$(cat "$STATE_FILE")" = "$current_pair" ]; then
        exit 0
    fi

    for svg in "$THEME_DIR"/scalable/places/*.svg \
               "$THEME_DIR/scalable/mimetypes/inode-directory.svg" \
               "$THEME_DIR/scalable/status/folder-open.svg" \
               "$THEME_DIR/scalable/status/folder-drag-accept.svg"; do
        update_svg_back_folder "$svg"
    done

    local tagged_svg
    while IFS= read -r tagged_svg; do
        update_svg_accent_tags "$tagged_svg"
    done < <(grep -rlE 'data-accent(-fill|-stroke)?=' "$THEME_DIR"/scalable/apps "$THEME_DIR"/scalable/categories 2>/dev/null || true)

    printf "%s" "$current_pair" > "$STATE_FILE"
    gtk-update-icon-cache -f -t "$THEME_DIR" 2>/dev/null || true
    if [ "${1:-}" != "--no-reload" ]; then
        reload_desktop_caches
    fi
}

apply_theme_accent "${1:-}"
