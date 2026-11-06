#!/usr/bin/env bash
# Builds the "mono" GRUB theme: black, white-alpha greys, JetBrainsMono
# Nerd Font ExtraLight, square 1px outlines — the same language as hyprlock / sddm / quickshell.
#
# Normally run by theme.nix during nixos-rebuild; by hand it is only useful
# for previewing, and then pulls grub2/imagemagick from the system-pinned nixpkgs.
#
#   ./build.sh HEIGHT OUT      e.g. ./build.sh 1080 /tmp/mono
#
# Env overrides: TITLE, SUBTITLE, FONT_TEXT, FONT_ICONS
set -euo pipefail

if [[ $# -ne 2 ]]; then
    echo "usage: $0 HEIGHT OUT" >&2
    exit 1
fi

if ! command -v grub-mkfont >/dev/null || ! command -v magick >/dev/null; then
    [[ -n ${MONO_IN_NIX_SHELL:-} ]] && { echo "grub-mkfont/magick missing" >&2; exit 1; }
    export MONO_IN_NIX_SHELL=1
    exec nix shell nixpkgs#grub2 nixpkgs#imagemagick -c "$0" "$@"
fi

height=$1
out=$2

# the nix sandbox has no locale, and without UTF-8 bash leaves the \U glyph
# escapes below unexpanded
export LC_ALL=C.UTF-8

TITLE=${TITLE:-nixos}
SUBTITLE=${SUBTITLE:-select an entry}

font() { fc-match -f '%{file}' "$1"; }
FONT_TEXT=${FONT_TEXT:-$(font 'JetBrainsMono Nerd Font:style=ExtraLight')}
FONT_ICONS=${FONT_ICONS:-$(font 'JetBrainsMono Nerd Font Mono:style=Regular')}

# palette — white at the alphas hyprlock/quickshell use, flattened onto black
black="#000000"
white="#ffffff"
icon="#b3b3b3"    # 0.70  capslock outline
dim="#737373"     # 0.45  date line
user="#4d4d4d"    # 0.30  username line
select="#333333"  # 0.20  launcher selection tint
stroke="#2e2e2e"  # 0.18  panel stroke
surface="#141414" #       surface_container

# everything is designed at 1080p and scaled from there
px() { awk -v v="$1" -v s="$height" 'BEGIN { r = v * s / 1080; printf "%d", (r < 1 ? 1 : r + 0.5) }'; }

title_size=$(px 140)
item_size=$(px 18)
small_size=$(px 14)
term_size=$(px 16)
icon_size=$(px 20)

accent=$(px 2)
menu_w=$(px 840)
menu_rows=6
item_h=$(px 36)
item_gap=$(px 4)
list_pad=$(px 12)
row_pad=$(px 12)
term_pad=$(px 14)
bar_h=28 # grub's hard minimum for progress_bar

if [[ -e $out && -n $(ls -A "$out") ]]; then
    echo "$out already exists and is not empty" >&2
    exit 1
fi
mkdir -p "$out/icons"
cd "$out"

# ── fonts ────────────────────────────────────────────────────────────────
# grub-mkfont names every face "<family> Regular <size>", so the weight goes
# in the family name
range="0x20-0x7E,0xA0-0x17F,0x2010-0x2027,0x2190-0x21FF,0x2500-0x259F,0x25A0-0x25FF,0x2713-0x2717"
mkfont() { grub-mkfont -r "$range" -n "$1" -s "$2" -o "$3" "$4" 2>/dev/null; }

family="JetBrainsMono Nerd Font ExtraLight"
for size in $(printf '%s\n' "$item_size" "$small_size" "$term_size" | sort -un); do
    mkfont "$family" "$size" "extralight-$size.pf2" "$FONT_TEXT"
done

item_font="$family Regular $item_size"
small_font="$family Regular $small_size"
term_font="$family Regular $term_size"

# ── title ────────────────────────────────────────────────────────────────
# pf2 glyphs are 1-bit, so the big wordmark is an antialiased png instead
magick -background none -fill "$white" -font "$FONT_TEXT" -pointsize "$title_size" \
    label:"$TITLE" -trim +repage title.png
title_w=$(magick identify -format '%w' title.png)
title_h=$(magick identify -format '%h' title.png)

# ── pixmaps ──────────────────────────────────────────────────────────────
solid() { magick -size "$1x$2" "xc:$3" "$4"; }

# quickshell PanelSurface as a 9-slice: black, 1px stroke, 2px white top
# edge, optionally with inner padding baked into the borders
frame() {
    local name=$1 pad=$2
    local side=$((1 + pad)) top=$((accent + pad)) bottom=$((pad + 1))
    solid 1 1 "$black" "${name}_c.png"
    magick -size "1x$top" "xc:$black" -fill "$white" -draw "rectangle 0,0 0,$((accent - 1))" "${name}_n.png"
    magick -size "1x$bottom" "xc:$black" -fill "$stroke" -draw "point 0,$pad" "${name}_s.png"
    magick -size "${side}x1" "xc:$black" -fill "$stroke" -draw "point 0,0" "${name}_w.png"
    magick "${name}_w.png" -flop "${name}_e.png"
    magick -size "${side}x$top" "xc:$black" \
        -fill "$stroke" -draw "line 0,0 0,$((top - 1))" \
        -fill "$white" -draw "rectangle 0,0 $((side - 1)),$((accent - 1))" "${name}_nw.png"
    magick "${name}_nw.png" -flop "${name}_ne.png"
    magick -size "${side}x$bottom" "xc:$black" -fill "$stroke" \
        -draw "line 0,0 0,$pad" -draw "line 0,$pad $((side - 1)),$pad" "${name}_sw.png"
    magick "${name}_sw.png" -flop "${name}_se.png"
}

# the menu pads itself through item_padding; the console needs it baked in
frame menu 0
frame terminal_box "$term_pad"

# selection: launcher row tint with a 2px white edge on the left; plain rows
# get the same left inset so nothing shifts when the selection moves
row_inset=$((accent + row_pad))
solid 1 1 "$select" select_c.png
magick -size "${row_inset}x1" "xc:$select" -fill "$white" \
    -draw "rectangle 0,0 $((accent - 1)),0" select_w.png
solid 1 1 none item_c.png
solid "$row_inset" 1 none item_w.png

# scrollbar: a hairline track with a dim thumb
solid 1 1 "$surface" scrollbar_c.png
solid 1 1 "$dim" scrollthumb_c.png

# timeout bar: grub won't draw it under 28px, so the box is transparent
# above and below and only a 2px line stays visible
bar_t=$(((bar_h - accent) / 2))
solid 1 "$bar_t" none progress_bar_n.png
solid 1 $((bar_h - accent - bar_t)) none progress_bar_s.png
solid 1 1 "$surface" progress_bar_c.png
solid 1 1 "$white" progress_highlight_c.png

# ── icons ────────────────────────────────────────────────────────────────
glyph() {
    local name=$1 char=$2
    magick -background none -fill "$icon" -font "$FONT_ICONS" -pointsize $((icon_size * 3)) \
        label:"$char" -trim +repage -resize "${icon_size}x${icon_size}" \
        -gravity center -extent "${icon_size}x${icon_size}" "icons/$name.png"
}

glyph nixos $''
glyph linux $''
glyph windows $'\U000f05b3'
glyph arch $''
glyph debian $''
glyph fedora $''
glyph ubuntu $''
glyph submenu $'\U000f0142'
glyph efi $'\U000f0493'
glyph memtest $'\U000f035b'
glyph recovery $'\U000f0450'
glyph shutdown $'\U000f0425'
glyph restart $'\U000f0709'

for alias in gnu-linux:linux gnu:linux os:linux uefi:efi firmware:efi \
    microsoft:windows reboot:restart poweroff:shutdown halt:shutdown; do
    cp "icons/${alias#*:}.png" "icons/${alias%%:*}.png"
done

# grub's png reader only takes 8-bit RGB/RGBA; magick would otherwise pick
# grayscale or palette for these flat images
for f in *.png icons/*.png; do magick "$f" "PNG32:$f"; done

# ── theme.txt ────────────────────────────────────────────────────────────
# vertical rhythm follows hyprlock: big thin wordmark, dim line, box, faint line
# (offsets are from the screen's vertical centre)
title_top=$(px 290)
subtitle_top=$(px 132)
menu_top=$(px 86)
menu_h=$((menu_rows * (item_h + item_gap) - item_gap + 2 * list_pad + accent + 1))
line_y=$((menu_h - menu_top + $(px 24)))
bar_top=$((line_y - bar_t))
timeout_top=$((line_y + accent + $(px 12)))
hint_bottom=$(px 64)
line_h=$(px 24)

cat > theme.txt <<EOF
# mono — generated by build.sh for ${height}p, edit build.sh instead

title-text: ""
desktop-color: "$black"

message-font: "$item_font"
message-color: "$dim"
message-bg-color: "$black"

terminal-font: "$term_font"
terminal-box: "terminal_box_*.png"
terminal-left: "6%"
terminal-top: "6%"
terminal-width: "88%"
terminal-height: "82%"
terminal-border: "0"

+ image {
    left = 50%-$((title_w / 2))
    top = 50%-$title_top
    width = $title_w
    height = $title_h
    file = "title.png"
}

+ label {
    left = 0
    top = 50%-$subtitle_top
    width = 100%
    height = $line_h
    align = "center"
    text = "$SUBTITLE"
    font = "$item_font"
    color = "$dim"
}

+ boot_menu {
    left = 50%-$((menu_w / 2))
    top = 50%-$menu_top
    width = $menu_w
    height = $menu_h

    item_font = "$item_font"
    selected_item_font = "$item_font"
    item_color = "$dim"
    selected_item_color = "$white"

    item_height = $item_h
    item_padding = $list_pad
    item_spacing = $item_gap
    icon_width = $icon_size
    icon_height = $icon_size
    item_icon_space = $(px 14)

    menu_pixmap_style = "menu_*.png"
    item_pixmap_style = "item_*.png"
    selected_item_pixmap_style = "select_*.png"

    scrollbar = true
    scrollbar_width = $accent
    scrollbar_slice = "center"
    scrollbar_right_pad = $(px 6)
    scrollbar_top_pad = $list_pad
    scrollbar_bottom_pad = $list_pad
    scrollbar_frame = "scrollbar_*.png"
    scrollbar_thumb = "scrollthumb_*.png"
}

+ progress_bar {
    id = "__timeout__"
    left = 50%-$((menu_w / 2))
    top = 50%+$bar_top
    width = $menu_w
    height = $bar_h
    show_text = false
    bar_style = "progress_bar_*.png"
    highlight_style = "progress_highlight_*.png"
}

+ label {
    id = "__timeout__"
    left = 0
    top = 50%+$timeout_top
    width = 100%
    height = $line_h
    align = "center"
    text = "booting in %ds"
    font = "$small_font"
    color = "$user"
}

+ label {
    left = 0
    top = 100%-$hint_bottom
    width = 100%
    height = $line_h
    align = "center"
    text = "↑↓ select   ·   enter boot   ·   e edit   ·   c console"
    font = "$small_font"
    color = "$select"
}
EOF

echo "built $out"
