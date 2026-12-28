#!/usr/bin/env bash
# The ReShade pack compiles: vkBasalt's own FX compiler takes monoscope.fx with
# the settings of a preset, and a Vulkan driver builds its passes from the result.
#
# No graphics card and no screen: vkcube draws a few frames with Mesa's software
# driver on a virtual X screen. vkBasalt only logs what does not compile and goes
# on without it, so its log is read here, and a shader broken on purpose must be
# found first. Then the screen itself is read: a set that is still cold is dark,
# one that started warm is lit. What the picture looks like is test_vkbasalt_runtime.sh's work.
#
# Needs Linux with vkbasalt, vulkan-tools, mesa-vulkan-drivers, xvfb, xauth; exit 77 without them.
# Usage: test_reshade_compile.sh [PRESET...]
set -u

CRT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# RESHADE_MUST_RUN=1, as on the forge: what is missing is a failure and no skip.
skip() { [ -n "${RESHADE_MUST_RUN:-}" ] && { echo "FAIL: $1"; exit 1; }; echo "SKIP: $1"; exit 77; }
for tool in vkcube xvfb-run; do
    command -v "$tool" >/dev/null || skip "$tool missing"
done
soft="${VK_DRIVER_FILES:-$(ls /usr/share/vulkan/icd.d/lvp_icd*.json 2>/dev/null | head -n 1)}"
[ -n "$soft" ] || skip "Mesa's software driver missing"

# compile NAME FX CONF: the log of vkBasalt goes to $WORK/NAME.log
compile() {
    sed -e "s|@MONOSCOPE_FX@|$2|" -e "s|@MONOSCOPE_DIR@|$(dirname "$2")|" "$3" > "$WORK/$1.conf"
    VK_DRIVER_FILES="$soft" VK_ICD_FILENAMES="$soft" ENABLE_VKBASALT=1 \
        VKBASALT_CONFIG_FILE="$WORK/$1.conf" VKBASALT_LOG_LEVEL=debug VKBASALT_LOG_FILE="$WORK/$1.log" \
        timeout 120 xvfb-run -a -s "-screen 0 640x480x24" vkcube --width 320 --height 240 --c 3 > "$WORK/$1.run" 2>&1
}
# vkBasalt marks the compiler's warnings as errors too, and a setting that it cannot read only as a warning.
errors() { grep -hE 'vkBasalt err|vkBasalt warn: +invalid|error X[0-9]+' "$WORK/$1.log" "$WORK/$1.run" 2>/dev/null | grep -vE 'warning X[0-9]+'; }
told() { echo "--- $1"; tail -n 25 "$WORK/$1.run"; [ ! -f "$WORK/$1.log" ] || tail -n 25 "$WORK/$1.log"; }

FX="$CRT/reshade/Shaders/monoscope.fx"
CONF="$CRT/reshade/vkBasalt"

mkdir "$WORK/broken"
sed 's/^technique Monoscope/float broken() { return not_declared_anywhere; }\n&/' "$FX" > "$WORK/broken/monoscope.fx"
cmp -s "$FX" "$WORK/broken/monoscope.fx" && { echo "FAIL: the shader could not be broken for the trial"; exit 1; }
compile broken "$WORK/broken/monoscope.fx" "$CONF/trinitron-pvm.conf"
if ! grep -qi vkbasalt "$WORK/broken.log" "$WORK/broken.run" 2>/dev/null; then
    told broken; skip "vkBasalt did not load"
fi
errors broken | grep -q not_declared_anywhere || { told broken; echo "FAIL: a broken shader was not noticed"; exit 1; }

[ $# -gt 0 ] || set -- trinitron-pvm commodore-1702-1983 vt-amber radar-p7 rca-ct100-1954
fails=0
for preset in "$@"; do
    compile "$preset" "$FX" "$CONF/$preset.conf"; rc=$?
    if [ $rc -ne 0 ]; then told "$preset"; echo "FAIL($preset): the program ended with $rc"; fails=$((fails + 1))
    elif [ -n "$(errors "$preset")" ]; then errors "$preset" | head -n 20; echo "FAIL($preset): it does not compile"; fails=$((fails + 1))
    elif ! grep -qiE 'created reshade shaderModule|finished creating Reshade effect' "$WORK/$preset.log" "$WORK/$preset.run"; then
        told "$preset"; echo "FAIL($preset): no effect was made"; fails=$((fails + 1))
    else echo "ok $preset, $(cat "$WORK/$preset.log" "$WORK/$preset.run" 2>/dev/null | grep -cE 'warning X[0-9]+') warnings"; fi
done
# light NAME SETTING...: the light in the middle of the window, 0 to 255, two seconds after the start.
# vkcube's scene is dark grey, so the contrast is turned up; clear glass reflects nothing, so dark is black.
light() {
    local name=$1; shift
    { cat "$WORK/vt-amber.conf"; printf '%s\n' "Ghost_GlassTint = 1" "Ghost_Contrast = 2.2" "Ghost_Brightness = 0.25" "Ghost_ScanLines = 120" "$@"; } | awk -F' *= *' '{v[$1]=$0; if (!($1 in n)) {n[$1]=++c; k[c]=$1}} END {for (i=1; i<=c; i++) print v[k[i]]}' > "$WORK/$name.conf"
    mkdir "$WORK/$name.screen"
    VK_DRIVER_FILES="$soft" VK_ICD_FILENAMES="$soft" ENABLE_VKBASALT=1 VKBASALT_CONFIG_FILE="$WORK/$name.conf" VKBASALT_LOG_FILE="$WORK/$name.log" \
        timeout 60 xvfb-run -a -s "-screen 0 320x240x24 -fbdir $WORK/$name.screen" sh -c '
            vkcube --width 320 --height 240 & cube=$!; sleep 2; cp "$1"/Xvfb_screen0 "$1"/taken; kill $cube' _ "$WORK/$name.screen" > "$WORK/$name.run" 2>&1
    python3 - "$WORK/$name.screen/taken" <<'PYEOF'
import struct, sys
with open(sys.argv[1], "rb") as f:
    data = f.read()
head = struct.unpack(">25I", data[:100])        # XWD: see X11/XWDFile.h
start, wide, high, bits, line = head[0] + 12 * head[19], head[4], head[5], head[11], head[12]
step = bits // 8
middle = [max(data[start + y * line + x * step:][:3]) for y in range(high // 4, 3 * high // 4) for x in range(wide // 4, 3 * wide // 4)]
print(round(sum(middle) / len(middle)))
PYEOF
}
if [ $fails -eq 0 ] && [ -f "$WORK/vt-amber.conf" ]; then
    cold=$(light cold "Ghost_PowerStart = 0" "Ghost_FirstLight = 1000")
    warm=$(light warm "Ghost_PowerStart = 1" "Ghost_FirstLight = 1000")
    up=$(light up "Ghost_PowerStart = 0" "Ghost_FirstLight = 0" "Ghost_FullPicture = 0.1")
    echo "light: cold ${cold:-?}, warm ${warm:-?}, come on ${up:-?}"
    [ "${cold:-99}" -le 1 ] && [ "${warm:-0}" -ge 60 ] && [ "$((${up:-0} * 4))" -ge "$((${warm:-0} * 3))" ] || { told warm; echo "FAIL: a set does not come on as set"; fails=$((fails + 1)); }
fi
echo "RESHADE: $(($# - fails))/$# presets compiled, and a broken shader is noticed"
[ $fails -eq 0 ]
