#!/usr/bin/env python3
# Generate the whole-screen ReShade/gamescope pack.
#
# Output layout:
#   reshade/Shaders/monoscope.fx
#   reshade/Presets/<preset>.ini
#   reshade/README.md
#
# This is intentionally a native ReShade FX implementation instead of a
# textual GLSL->HLSL dump. ReShade and gamescope both execute .fx effects as
# full-screen post-process passes, and ReShade target textures persist across
# frames. The technique uses that to keep a real phosphor state:
#   pass 0: update StateA from backbuffer + previous StateB
#   pass 1: present StateA through tube optics
#   pass 2: copy StateA to StateB for the next frame

import argparse
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
CRT = os.path.dirname(HERE)


PARAM_MAP = {
    "brightness": "Ghost_Brightness",
    "contrast": "Ghost_Contrast",
    "focus": "Ghost_Focus",
    "curve_radius": "Ghost_CurveRadius",
    "corner_radius": "Ghost_CornerRadius",
    "bezel": "Ghost_Bezel",
    "scan_lines": "Ghost_ScanLines",
    "scan_min_width": "Ghost_SpotSize",
    "scan_bloom": "Ghost_Bloom",
    "h_bandwidth": "Ghost_Bandwidth",
    "mask_strength": "Ghost_MaskStrength",
    "persistence": "Ghost_Persistence",
    "trail_tint": "Ghost_TrailTint",
    "halation": "Ghost_Halation",
    "diffusion": "Ghost_Diffusion",
    "glass_tint": "Ghost_GlassTint",
    "noise": "Ghost_Noise",
    "vector_trace": "Ghost_VectorTrace",
    "radar_overlay": "Ghost_RadarOverlay",
    "radar_sweep": "Ghost_RadarSweep",
    "radar_sweep_rate": "Ghost_RadarSweepRate",
}

ENUM_MAP = {
    "phosphor": {
        "p22": 0,
        "p22_d93": 1,
        "p1": 2,
        "p31": 3,
        "p39": 4,
        "p3": 5,
        "p134": 6,
        "p4": 7,
        "paperwhite": 8,
        "p7": 9,
        "p11": 10,
        "dvst": 11,
        "pdp": 12,
        "p22_1954": 13,
    },
    "mask_type": {"none": 0, "grille": 1, "slot": 2, "delta": 3},
    "geom_mode": {"flat": 0, "cylindrical": 1, "spherical": 2},
    "power_start": {"cold": 0, "warm": 1},
}
ENUM_UNIFORMS = {"phosphor": "Ghost_Phosphor", "mask_type": "Ghost_MaskType", "geom_mode": "Ghost_Geometry",
                 "power_start": "Ghost_PowerStart"}

# What only shows through the numbers that switching_on() makes of it.
DERIVED = {
    "era": ("Ghost_FirstLight", "Ghost_FullPicture", "Ghost_ColdFocus", "Ghost_ColdWidth", "Ghost_ColdHeight"),
    "tube_age": ("Ghost_FirstLight", "Ghost_FullPicture", "Ghost_ColdWidth"),
    "warmup_time_scale": ("Ghost_FirstLight", "Ghost_FullPicture", "Ghost_WarmGain"),
    "power_light": ("Ghost_FirstLight",),
    "power_rise": ("Ghost_FullPicture",),
}


def hash12(x, y):
    """hash12 of the shaders."""
    a, b = (x * 0.1031) % 1.0, (y * 0.1031) % 1.0
    d = a * (b + 33.33) + b * (a + 33.33) + a * (a + 33.33)
    return ((a + d + b + d) * (a + d)) % 1.0


def switching_on(params, values):
    """{uniform: value}: how this set comes on, by the rules of powerOnAt() in templates/phosphor-state.glsl.tmpl. That
    shader is compiled for one preset; this one is the same for all, so the rules are applied here. Its chance of
    8 % from one switch-on to the next is left out."""
    v = {key: values.get(key, spec["default"]) for key, spec in params.items()}
    scale, wear = v["warmup_time_scale"], min(max(v["burnin_vintage"], 0.0), 1.0)
    bend = min(max((v["curve_radius"] - 1.5) / 1.1, 0.0), 1.0)
    age = min(v["tube_age"], 1.0) if v["tube_age"] >= 0.0 else 1.0 - bend * bend * (3.0 - 2.0 * bend)
    colour = v["phosphor"] in ("p22", "p22_d93", "p22_1954")
    focus = width = height = 1.0
    lag = 0.0
    if v["phosphor"] == "pdp":
        light, rise = 7.0 * scale, 0.12
    elif v["phosphor"] == "dvst":
        light, rise = 16.0 * scale, 10.0 * scale
    else:
        vector, valves = v["vector_mode"] != "off", v["era"] == "tube60s"
        if vector or v["era"] == "ss80s":
            light, rise, lag = (7.0 + 5.0 * wear) * scale, (5.0 + 6.0 * wear) * scale, 0.35
        elif valves:
            light, rise, lag = (12.0 + 6.0 * (age + wear)) * scale, (8.0 + 5.0 * (age + wear)) * scale, 0.45
        else:
            light, rise, lag = (3.0 + 4.0 * wear) * scale, 2.6 * scale, 0.15
            if colour and v["mask_type"] == "grille":
                light, rise, lag = light + 1.2 * scale, 0.9 * scale, 0.04
        if vector:
            focus, width = 1.7, 1.0 + 0.04 * v["hv_breathing"]
            height = width
        elif not colour and (v["geom_mode"] == "flat" or v["phosphor"] == "p7"):
            focus = 1.9         # an instrument keeps its size
        elif valves:
            focus, width, height = 2.02, (0.58 - 0.08 * age) / 0.5 ** 0.5, 0.57 / 0.5 ** 0.5
        else:
            focus, width = 1.35 + 0.5 * wear, 1.0 - 0.05 * v["hv_breathing"]
            height = width
    light = v["power_light"] * scale if v["power_light"] > 0.0 else light
    rise = v["power_rise"] * scale if v["power_rise"] > 0.0 else rise
    lag = lag + 0.4 * wear if colour else 0.0
    late = [lag * hash12(v["h_bandwidth"] * 0.137 + v["curve_radius"] * 3.1, v["glass_tint"] * 57.0 + gun) for gun in (1, 2, 3)]
    return {"Ghost_FirstLight": light, "Ghost_FullPicture": rise, "Ghost_RedLate": late[0], "Ghost_GreenLate": late[1],
            "Ghost_BlueLate": late[2], "Ghost_ColdFocus": focus, "Ghost_ColdWidth": width, "Ghost_ColdHeight": height,
            "Ghost_WarmGain": 0.0 if v["phosphor"] == "pdp" else max(300.0 * scale, 1.0)}


def is_drawn(key):
    return key in PARAM_MAP or key in ENUM_MAP or key in DERIVED


FX = r'''// monoscope whole-screen CRT for ReShade and gamescope.
// Generated by transpile_reshade.py. Re-run the generator after schema edits.

// Self-contained on purpose: vkBasalt ships no ReShade headers, so the one
// thing we used from ReShade.fxh — the fullscreen-triangle vertex shader —
// is inlined here (same implementation; Windows ReShade accepts
// header-free effects). BUFFER_* macros are injected by every host.
void PostProcessVS(in uint id : SV_VertexID,
                   out float4 position : SV_Position,
                   out float2 texcoord : TEXCOORD)
{
    texcoord.x = (id == 2) ? 2.0 : 0.0;
    texcoord.y = (id == 1) ? 2.0 : 0.0;
    position = float4(texcoord * float2(2.0, -2.0) + float2(-1.0, 1.0),
                      0.0, 1.0);
}

uniform int Ghost_Phosphor <
    ui_type = "combo";
    ui_items = "P22 color\0P22 D93\0P1 scope\0P31 green\0P39 long green\0P3 amber\0P134 amber\0P4 white\0Paperwhite\0P7 radar\0P11 blue\0DVST-ish\0PDP-ish\0First colour tubes (1954)\0";
    ui_label = "Tube phosphor";
> = 0;
uniform int Ghost_MaskType <
    ui_type = "combo";
    ui_items = "none\0grille\0slot\0delta\0";
    ui_label = "Mask";
> = 1;
uniform int Ghost_Geometry <
    ui_type = "combo";
    ui_items = "flat\0cylindrical\0spherical\0";
    ui_label = "Geometry";
> = 1;

uniform float Ghost_Brightness < ui_label = "Brightness"; ui_min = -0.25; ui_max = 0.25; ui_step = 0.005; > = 0.0;
uniform float Ghost_Contrast < ui_label = "Contrast"; ui_min = 0.4; ui_max = 2.2; ui_step = 0.01; > = 1.0;
uniform float Ghost_Focus < ui_label = "Focus"; ui_min = 0.6; ui_max = 2.5; ui_step = 0.01; > = 1.0;
uniform float Ghost_CurveRadius < ui_label = "Face radius"; ui_min = 1.5; ui_max = 8.0; ui_step = 0.1; > = 4.0;
uniform float Ghost_CornerRadius < ui_label = "Corner"; ui_min = 0.0; ui_max = 0.09; ui_step = 0.002; > = 0.02;
uniform float Ghost_Bezel < ui_label = "Bezel shade"; ui_min = 0.0; ui_max = 1.0; ui_step = 0.01; > = 0.35;
uniform float Ghost_ScanLines < ui_label = "Raster lines"; ui_min = 120.0; ui_max = 1600.0; ui_step = 1.0; > = 480.0;
uniform float Ghost_SpotSize < ui_label = "Spot size"; ui_min = 0.2; ui_max = 0.8; ui_step = 0.005; > = 0.32;
uniform float Ghost_Bloom < ui_label = "Beam bloom"; ui_min = 0.0; ui_max = 1.0; ui_step = 0.01; > = 0.55;
uniform float Ghost_Bandwidth < ui_label = "Bandwidth"; ui_min = 180.0; ui_max = 1400.0; ui_step = 10.0; > = 420.0;
uniform float Ghost_MaskStrength < ui_label = "Mask depth"; ui_min = 0.0; ui_max = 1.0; ui_step = 0.01; > = 0.35;
uniform float Ghost_Persistence < ui_label = "Persistence"; ui_min = 0.0; ui_max = 8.0; ui_step = 0.05; > = 1.0;
uniform float Ghost_TrailTint < ui_label = "Tail tint"; ui_min = 0.0; ui_max = 1.0; ui_step = 0.01; > = 0.6;
uniform float Ghost_Halation < ui_label = "Halation"; ui_min = 0.0; ui_max = 0.25; ui_step = 0.005; > = 0.06;
uniform float Ghost_Diffusion < ui_label = "Glass glow"; ui_min = 0.0; ui_max = 0.3; ui_step = 0.005; > = 0.08;
uniform float Ghost_GlassTint < ui_label = "Glass"; ui_min = 0.25; ui_max = 1.0; ui_step = 0.01; > = 0.75;
uniform float Ghost_Noise < ui_label = "Snow"; ui_min = 0.0; ui_max = 0.1; ui_step = 0.002; > = 0.005;
uniform float Ghost_VectorTrace < ui_label = "Vector beam"; ui_min = 0.0; ui_max = 1.0; ui_step = 0.01; > = 0.0;
uniform float Ghost_RadarOverlay < ui_label = "PPI graticule"; ui_min = 0.0; ui_max = 1.0; ui_step = 0.01; > = 0.0;
uniform float Ghost_RadarSweep < ui_label = "PPI sweep"; ui_min = 0.0; ui_max = 1.0; ui_step = 0.01; > = 0.0;
uniform float Ghost_RadarSweepRate < ui_label = "Sweep RPM"; ui_min = 1.0; ui_max = 60.0; ui_step = 0.5; > = 12.0;
uniform int Ghost_PowerStart < ui_type = "combo"; ui_items = "cold: it warms up\0warm: it has been on\0"; ui_label = "Start"; > = 0;
uniform float Ghost_FirstLight < ui_label = "First light after (s)"; ui_min = 0.0; ui_max = 30.0; ui_step = 0.05; > = 1.05;
uniform float Ghost_FullPicture < ui_label = "From there to a full picture (s)"; ui_min = 0.0; ui_max = 30.0; ui_step = 0.05; > = 0.75;
uniform float Ghost_RedLate < ui_label = "Red gun late"; ui_min = 0.0; ui_max = 0.9; ui_step = 0.01; > = 0.0;
uniform float Ghost_GreenLate < ui_label = "Green gun late"; ui_min = 0.0; ui_max = 0.9; ui_step = 0.01; > = 0.0;
uniform float Ghost_BlueLate < ui_label = "Blue gun late"; ui_min = 0.0; ui_max = 0.9; ui_step = 0.01; > = 0.0;
uniform float Ghost_ColdFocus < ui_label = "Spot size at first light"; ui_min = 1.0; ui_max = 3.0; ui_step = 0.01; > = 1.35;
uniform float Ghost_ColdWidth < ui_label = "Picture width at first light"; ui_min = 0.3; ui_max = 1.1; ui_step = 0.01; > = 1.0;
uniform float Ghost_ColdHeight < ui_label = "Picture height at first light"; ui_min = 0.3; ui_max = 1.1; ui_step = 0.01; > = 1.0;
uniform float Ghost_WarmGain < ui_label = "Brightness still rises for (s)"; ui_min = 0.0; ui_max = 300.0; ui_step = 1.0; > = 45.0;
uniform float Ghost_FrameTime < source = "frametime"; hidden = true; >;
uniform float Ghost_Timer < source = "timer"; hidden = true; >;

texture2D Ghost_BackBuffer : COLOR;
texture2D Ghost_StateA { Width = BUFFER_WIDTH; Height = BUFFER_HEIGHT; Format = RGBA16F; };
texture2D Ghost_StateB { Width = BUFFER_WIDTH; Height = BUFFER_HEIGHT; Format = RGBA16F; };

sampler2D BackBufferSampler { Texture = Ghost_BackBuffer; };
sampler2D StateASampler { Texture = Ghost_StateA; };
sampler2D StateBSampler { Texture = Ghost_StateB; };

static const float3 LUMA = float3(0.299, 0.587, 0.114);
static const float PI = 3.14159265359;

float hash12(float2 p)
{
    float3 p3 = frac(float3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return frac((p3.x + p3.y) * p3.z);
}

// How far the set has come on: 0 at first light, 1 at a full picture. The timer
// of the host starts with the effect, so nothing has to be remembered.
float warmth()
{
    if (Ghost_PowerStart == 1) return 1.0;
    return (Ghost_Timer * 0.001 - Ghost_FirstLight) / max(Ghost_FullPicture, 0.001);
}

float3 gunEmission()
{
    float3 late = float3(Ghost_RedLate, Ghost_GreenLate, Ghost_BlueLate);
    return smoothstep(late, float3(1.0, 1.0, 1.0), warmth() * float3(1.0, 1.0, 1.0));
}

// The high voltage and the deflection settle a little before the light does.
float settled()
{
    return smoothstep(0.0, 0.8, warmth());
}

float focusNow()
{
    return Ghost_Focus * lerp(Ghost_ColdFocus, 1.0, settled());
}

// A cathode goes on gaining emission after the picture is up.
float cathodeGain()
{
    if (Ghost_PowerStart == 1 || Ghost_WarmGain <= 0.0) return 1.0;
    return 1.0 - 0.25 * exp(-3.0 * Ghost_Timer * 0.001 / Ghost_WarmGain);
}

bool oneColour()
{
    return Ghost_Phosphor >= 2 && Ghost_Phosphor < 12;
}

float3 phosphorTint(int ph)
{
    if (ph == 3) return float3(0.23, 1.00, 0.34);
    if (ph == 4) return float3(0.18, 0.95, 0.25);
    if (ph == 5 || ph == 6) return float3(1.00, 0.58, 0.14);
    if (ph == 7 || ph == 8) return float3(0.92, 0.95, 1.00);
    if (ph == 9) return float3(0.41, 0.585, 1.00);
    if (ph == 10) return float3(0.25, 0.45, 1.00);
    return float3(1.0, 1.0, 1.0);
}

float3 tauFor(int ph)
{
    if (ph == 3) return float3(0.0003, 0.025, 0.0);
    if (ph == 4) return float3(0.040, 0.17, 0.0);
    if (ph == 5) return float3(0.0056, 0.040, 0.0);
    if (ph == 6) return float3(0.006, 0.350, 0.0);
    if (ph == 7) return float3(0.00014, 0.025, 0.0);
    if (ph == 8) return float3(0.0004, 0.020, 0.0);
    if (ph == 9) return float3(0.00025, 8.0, 0.120);
    if (ph == 10) return float3(0.00015, 0.005, 0.0);
    return float3(0.001, 0.045 * (0.5 + Ghost_TrailTint), 0.012);
}

float decayOne(float s, float dt, float tauHi, float knee, float tauLo)
{
    if (s <= 0.0 || Ghost_Persistence <= 0.0) return 0.0;
    tauHi *= Ghost_Persistence;
    tauLo *= Ghost_Persistence;
    if (s > knee) {
        float tKnee = tauHi * log(max(s / knee, 1.0001));
        if (dt <= tKnee) return s * exp(-dt / tauHi);
        return knee * exp(-(dt - tKnee) / tauLo);
    }
    return s * exp(-dt / tauLo);
}

float3 srgbToLinear(float3 c)
{
    return pow(max(c, 0.0), 2.2);
}

float3 signalToDrive(float3 linearContent)
{
    float3 signal = pow(max(linearContent, 0.0), 1.0 / 2.2);
    signal = saturate(signal * Ghost_Contrast + Ghost_Brightness);
    return pow(signal, 2.4);
}

float4 UpdateStatePS(float4 pos : SV_Position, float2 uv : TEXCOORD) : SV_Target
{
    float dt = min(Ghost_FrameTime * 0.001, 0.1);
    float4 hist = tex2D(StateBSampler, uv);
    float3 drive = signalToDrive(srgbToLinear(tex2D(BackBufferSampler, uv).rgb)) * gunEmission();
    float mono = dot(drive, LUMA);
    float3 tau = tauFor(Ghost_Phosphor);

    float3 decayed;
    if (Ghost_Phosphor == 9) {
        float blue = decayOne(hist.r, dt, tau.x, 0.10, 0.008);
        float targetYellow = max(hist.g, max(mono, blue));
        float yellow = lerp(hist.g, targetYellow, 1.0 - exp(-dt / max(tau.z, 1e-4)));
        yellow = max(yellow * exp(-dt / max(tau.y, 1e-4)), mono * 0.35);
        decayed = float3(max(blue, mono), yellow, 0.0);
    } else if (oneColour()) {
        decayed = float3(decayOne(hist.r, dt, tau.x, 0.10, tau.y), 0.0, 0.0);
        decayed.r = max(decayed.r, mono);
    } else if (Ghost_Phosphor == 13) {
        float3 tau54 = float3(0.01216, 0.01086, 0.00001) * max(Ghost_Persistence, 0.001);
        decayed = max(hist.rgb * exp(-dt / tau54), drive);
    } else {
        decayed.r = max(decayOne(hist.r, dt, 0.001, 0.10, tau.x), drive.r);
        decayed.g = max(decayOne(hist.g, dt, 0.0004, 0.10, tau.y), drive.g);
        decayed.b = max(decayOne(hist.b, dt, 0.0003, 0.08, tau.z), drive.b);
    }

    float dose = saturate(hist.a + dot(decayed, LUMA) * dt * 0.00012);
    return float4(decayed, dose);
}

float2 warpToTube(float2 uv)
{
    float2 p = uv * 2.0 - 1.0;
    if (Ghost_Geometry != 0) {
        float radius = max(Ghost_CurveRadius, 1.0);
        float spherical = Ghost_Geometry == 2 ? 1.0 : 0.0;
        float2 bend = float2(p.x * p.y * p.y, p.y * p.x * p.x * spherical) / radius;
        p += bend;
    }
    return p * 0.5 + 0.5;
}

float3 sampleVector(float2 uv)
{
    float2 px = float2(BUFFER_RCP_WIDTH, BUFFER_RCP_HEIGHT);
    float sigma = max(Ghost_SpotSize * 1.8 * focusNow(), 0.55);
    float3 acc = 0.0;
    float wsum = 0.0;
    [unroll] for (int y = -2; y <= 2; ++y) {
        [unroll] for (int x = -2; x <= 2; ++x) {
            float2 d = float2(x, y);
            float w = exp(-0.5 * dot(d, d) / (sigma * sigma));
            acc += tex2D(StateASampler, uv + d * px).rgb * w;
            wsum += w;
        }
    }
    return acc / max(wsum, 1e-4);
}

float3 sampleRaster(float2 uv)
{
    float lines = max(Ghost_ScanLines, 1.0);
    float srcY = uv.y * lines - 0.5;
    float y0 = floor(srcY);
    float aspect = BUFFER_WIDTH * BUFFER_RCP_HEIGHT;
    float sigmaX = max(BUFFER_WIDTH / (Ghost_Bandwidth * aspect) * 0.45 * focusNow(), 0.28);
    float3 acc = 0.0;
    [unroll] for (int l = 0; l < 2; ++l) {
        float ly = y0 + l;
        float lineV = (ly + 0.5) / lines;
        float dy = srcY - ly;
        float lum = dot(tex2D(StateASampler, float2(uv.x, lineV)).rgb, LUMA);
        float sigma = Ghost_SpotSize * (1.0 + Ghost_Bloom * 1.4 * pow(saturate(lum), 0.62)) * focusNow();
        float wLine = exp(-0.5 * (dy / sigma) * (dy / sigma)) / (sigma * 2.5066283);
        float3 lineAcc = 0.0;
        float wsum = 0.0;
        [unroll] for (int i = -2; i <= 2; ++i) {
            float dx = i;
            float wx = exp(-0.5 * (dx / sigmaX) * (dx / sigmaX));
            lineAcc += tex2D(StateASampler, float2(uv.x + dx * BUFFER_RCP_WIDTH, lineV)).rgb * wx;
            wsum += wx;
        }
        acc += wLine * lineAcc / max(wsum, 1e-4);
    }
    return acc;
}

float linePulse(float d, float width)
{
    return exp(-0.5 * (d / width) * (d / width));
}

float angleDelta(float a, float b)
{
    return abs(atan2(sin(a - b), cos(a - b)));
}

float3 radarLight(float2 uv)
{
    if (Ghost_RadarOverlay <= 0.0 && Ghost_RadarSweep <= 0.0) return 0.0;
    float aspect = BUFFER_WIDTH * BUFFER_RCP_HEIGHT;
    float2 p = (uv * 2.0 - 1.0) * float2(aspect, 1.0);
    float r = length(p);
    float a = atan2(p.y, p.x);
    float edge = 1.0 - smoothstep(0.96, 1.02, r);
    float ring = 0.0;
    [unroll] for (int i = 1; i <= 4; ++i) ring = max(ring, linePulse(abs(r - i * 0.2), 0.003));
    float cross = max(linePulse(abs(p.x), 0.0025), linePulse(abs(p.y), 0.0025)) * smoothstep(0.98, 0.86, r);
    float tick = 0.0;
    [unroll] for (int t = 0; t < 12; ++t) {
        float ta = -PI + t * PI / 6.0;
        float radial = smoothstep(0.98, 0.92, r) * smoothstep(0.78, 0.88, r);
        tick = max(tick, linePulse(angleDelta(a, ta) * max(r, 0.1), 0.0035) * radial);
    }
    float grid = saturate(ring * 0.55 + cross * 0.35 + tick * 0.8) * Ghost_RadarOverlay * edge;
    float sweepA = -0.5 * PI + Ghost_Timer * 0.001 * Ghost_RadarSweepRate * (2.0 * PI / 60.0);
    float da = angleDelta(a, sweepA);
    float sweep = (linePulse(da * max(r, 0.05), 0.010) + exp(-da * 14.0) * 0.22)
        * smoothstep(0.03, 0.10, r) * smoothstep(1.02, 0.92, r) * Ghost_RadarSweep * edge;
    return Ghost_Phosphor == 9 ? float3(grid * 0.55 + sweep * 1.7, grid * 0.35 + sweep * 0.45, 0.0)
                               : float3(grid + sweep, grid * 0.75 + sweep * 0.4, grid * 0.25);
}

float3 maskWeight(float2 uv)
{
    if (Ghost_MaskType == 0 || Ghost_MaskStrength <= 0.0 || oneColour())
        return 1.0;
    float x = uv.x * BUFFER_WIDTH;
    // No fmod: vkBasalt's embedded FX compiler has no fmod intrinsic, and
    // floor-mod is the semantics we actually want (x is non-negative here).
    float xi = floor(x);
    float m = xi - 3.0 * floor(xi / 3.0);
    float3 slot = m < 1.0 ? float3(1, 0, 0) : (m < 2.0 ? float3(0, 1, 0) : float3(0, 0, 1));
    return lerp(float3(1.0, 1.0, 1.0), slot * 2.2, Ghost_MaskStrength);
}

float4 PresentPS(float4 pos : SV_Position, float2 uv0 : TEXCOORD) : SV_Target
{
    float2 uv = warpToTube(uv0);
    uv = (uv - 0.5) / lerp(float2(Ghost_ColdWidth, Ghost_ColdHeight), float2(1.0, 1.0), settled()) + 0.5;
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0)
        return float4(float3(0.0035 * (1.0 - Ghost_GlassTint),
                             0.0035 * (1.0 - Ghost_GlassTint),
                             0.0035 * (1.0 - Ghost_GlassTint)), 1.0);

    float3 raster = sampleRaster(uv);
    // "vector" is a reserved word in vkBasalt's FX parser — keep it out.
    float3 stroke = sampleVector(uv);
    float3 light = lerp(raster, stroke, saturate(Ghost_VectorTrace));
    light += radarLight(uv) * saturate(warmth());

    float2 px = float2(BUFFER_RCP_WIDTH, BUFFER_RCP_HEIGHT);
    // Rotate the whole tap constellation per-pixel and per-frame, and sample
    // two radii. A fixed golden-angle ring at one radius resolves as discrete
    // ghost copies around a small bright source (the cursor) — the same
    // "12-cursor scatter" the GLSL halation kernel had before it was jittered.
    // Decorrelating the phase per pixel and frame lets the taps integrate
    // (spatially + in the eye) into the smooth halo the physics intends.
    float grot = hash12(pos.xy + Ghost_Timer * 0.017) * 6.2831853;
    float3 glow = 0.0;
    [unroll] for (int i = 0; i < 8; ++i) {
        float a = i * 2.39996 + grot;
        float2 d = float2(cos(a), sin(a));
        float r = (i < 4 ? 6.0 : 12.0);      // tight + wide skirt
        glow += tex2D(StateASampler, uv + d * px * r).rgb;
    }
    light += glow * (Ghost_Halation + Ghost_Diffusion) / 8.0;

    float3 emitted;
    if (Ghost_Phosphor == 9) {
        emitted = light.r * phosphorTint(9) + light.g * float3(0.517, 0.678, 0.101);
    } else if (oneColour()) {
        emitted = light.r * phosphorTint(Ghost_Phosphor);
    } else {
        emitted = light;
        if (Ghost_Phosphor == 13)      // as in whitePoint() of the main shader
            emitted = max(float3(dot(light, float3( 1.4018, -0.3933, -0.0085)),
                                 dot(light, float3(-0.0347,  1.0483, -0.0136)),
                                 dot(light, float3(-0.0242, -0.0550,  1.0792))), 0.0);
    }

    emitted *= maskWeight(uv0);
    emitted *= Ghost_GlassTint * cathodeGain();

    float2 p = uv0 * 2.0 - 1.0;
    float bezel = 1.0 - Ghost_Bezel * smoothstep(0.82, 1.12, length(p));
    float2 q = abs(p) - (1.0 - Ghost_CornerRadius);
    float corner = 1.0 - smoothstep(-0.004, 0.002, length(max(q, float2(0.0, 0.0))) - Ghost_CornerRadius);
    emitted *= bezel * corner;
    emitted += 0.0035 * (1.0 - Ghost_GlassTint) * corner;

    if (Ghost_Noise > 0.0) {
        float n = hash12(pos.xy + Ghost_Timer * 0.001);
        emitted *= 1.0 + Ghost_Noise * 2.0 * (n - 0.5);
    }

    return float4(pow(saturate(emitted), 1.0 / 2.2), 1.0);
}

float4 CopyStatePS(float4 pos : SV_Position, float2 uv : TEXCOORD) : SV_Target
{
    return tex2D(StateASampler, uv);
}

technique Monoscope <
    ui_label = "monoscope CRT";
    ui_tooltip = "Whole-screen CRT simulation with phosphor feedback, vector beam, and radar PPI overlay.";
>
{
    pass UpdatePhosphor
    {
        VertexShader = PostProcessVS;
        PixelShader = UpdateStatePS;
        RenderTarget = Ghost_StateA;
    }
    pass PresentTube
    {
        VertexShader = PostProcessVS;
        PixelShader = PresentPS;
    }
    pass RetainPhosphor
    {
        VertexShader = PostProcessVS;
        PixelShader = CopyStatePS;
        RenderTarget = Ghost_StateB;
    }
}
'''


README = '''# monoscope ReShade / gamescope pack

This pack is the whole-screen CRT target:

- Windows: install ReShade for the target app and add `reshade/Shaders` to
  the effect search path, then enable `monoscope.fx`.
- Wayland: run a game/app under gamescope with
  `gamescope --reshade-effect /path/to/monoscope.fx -- <command>`.
- Linux Vulkan apps (vkBasalt): `./install-vkbasalt.sh <preset>` writes
  `~/.config/vkBasalt/vkBasalt.conf` for that preset (the per-preset configs
  are in `vkBasalt/`), then run the app with `ENABLE_VKBASALT=1`. The fx is
  self-contained (no ReShade.fxh) and avoids the constructs vkBasalt's
  embedded FX compiler rejects; runtime-proven by
  `tests/test_vkbasalt_runtime.sh` (headless gamescope + vkcube capture
  with pixel-statistics assertions). See `VKBASALT.md` for the full
  compatibility history.

The `.fx` is not a fake screenshot filter. It has a persistent RGBA16F
phosphor state: one pass updates excitation from the live backbuffer and
previous retained state, one pass presents through tube optics, and one pass
retains that state for the next frame.

The existing libretro Slang pack remains the macOS-friendly shader pack for
RetroArch/Slang-capable hosts. A true macOS whole-desktop overlay still needs a
native ScreenCaptureKit/Metal app; this repo does not pretend that exists.

## What this pack draws, and what it does not

The `.fx` is a shader of its own, written by hand, and simpler than the two
GLSL passes that the other packs are made from. Of the @TOTAL@ parameters it
draws @DRAWN@. The others have no effect here, also where a preset sets them.

Drawn: @DRAWN_LIST@.

A set comes on as the preset says (`power_start`): cold, it warms up when the
effect is loaded, and again when the host loads it anew, as vkBasalt does when
a window changes its size; warm, the picture is there at once. In ReShade it is
"Start", in a vkBasalt config `Ghost_PowerStart` (0 cold, 1 warm). Switching
off is not drawn.

Not drawn:

@MISSING_LIST@
'''


def not_drawn(params):
    """The parameters that the .fx has no uniform for, by group."""
    groups = {}
    for key, spec in params.items():
        if not is_drawn(key):
            groups.setdefault(spec["group"], []).append(key)
    return groups


def readme(params):
    missing = not_drawn(params)
    drawn = [k for k in params if is_drawn(k)]
    names = lambda keys: ", ".join("`%s`" % k for k in keys)
    return (README.replace("@TOTAL@", str(len(params))).replace("@DRAWN@", str(len(drawn)))
            .replace("@DRAWN_LIST@", names(drawn))
            .replace("@MISSING_LIST@", "\n".join(
                "- %s: %s" % (group, names(keys)) for group, keys in missing.items())))


def load_params():
    with open(os.path.join(CRT, "params.json")) as f:
        return json.load(f)["params"]


def preset_names():
    pdir = os.path.join(CRT, "presets")
    return sorted(fn[:-5] for fn in os.listdir(pdir) if fn.endswith(".json"))


def fmt_ini(v):
    if isinstance(v, bool):
        return "1" if v else "0"
    if isinstance(v, int):
        return str(v)
    return "%.6g" % float(v)


def uniform_assignments(params, values):
    """(uniform, formatted-value) pairs for one preset — shared by the
    ReShade .ini and vkBasalt .conf emitters."""
    out = []
    for key, uniform in PARAM_MAP.items():
        spec = params[key]
        val = values.get(key, spec["default"])
        if spec["type"] == "enum" and isinstance(val, str):
            val = spec["values"][val]
        out.append((uniform, fmt_ini(val)))
    for key, mapping in ENUM_MAP.items():
        val = values.get(key, params[key]["default"])
        if isinstance(val, str):
            val = mapping[val]
        out.append((ENUM_UNIFORMS[key], fmt_ini(val)))
    out += [(uniform, fmt_ini(val)) for uniform, val in switching_on(params, values).items()]
    return out


def preset_ini(params, values):
    lines = ["Techniques=Monoscope", "", "[monoscope.fx]"]
    lines += ["%s=%s" % kv for kv in uniform_assignments(params, values)]
    return "\n".join(lines) + "\n"


def vkbasalt_conf(params, values, name):
    """vkBasalt does not read ReShade preset .ini files; it takes a flat
    key = value config with bare uniform overrides (shape validated live
    2026-07-19, see reshade/VKBASALT.md). The fx path placeholder is
    resolved by install-vkbasalt.sh."""
    lines = [
        "# monoscope vkBasalt config — preset %s (generated)" % name,
        "# Install: ../install-vkbasalt.sh %s   (or replace" % name,
        "# @MONOSCOPE_FX@ with the absolute path to Shaders/monoscope.fx",
        "# and point VKBASALT_CONFIG_FILE at this file).",
        "effects = monoscope",
        "monoscope = @MONOSCOPE_FX@",
        # vkBasalt 0.3.2.x asserts on empty include/texture paths even for
        # a self-contained fx — point both at the pack's Shaders dir.
        "reshadeIncludePath = @MONOSCOPE_DIR@",
        "reshadeTexturePath = @MONOSCOPE_DIR@",
        "enableOnLaunch = True",
    ]
    lines += ["%s = %s" % kv for kv in uniform_assignments(params, values)]
    return "\n".join(lines) + "\n"


INSTALL_VKBASALT = r'''#!/bin/sh
# install-vkbasalt.sh <preset> — write ~/.config/vkBasalt/vkBasalt.conf for
# one monoscope preset, with the fx path resolved to this checkout.
# Generated by transpile_reshade.py.
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
preset="${1:?usage: install-vkbasalt.sh <preset-name> (see vkBasalt/*.conf)}"
src="$here/vkBasalt/$preset.conf"
[ -f "$src" ] || { echo "no such preset conf: $src" >&2; exit 1; }
dest="${XDG_CONFIG_HOME:-$HOME/.config}/vkBasalt"
mkdir -p "$dest"
sed -e "s|@MONOSCOPE_FX@|$here/Shaders/monoscope.fx|" \
    -e "s|@MONOSCOPE_DIR@|$here/Shaders|" "$src" \
    > "$dest/vkBasalt.conf"
echo "installed $preset -> $dest/vkBasalt.conf"
echo "run your Vulkan app with ENABLE_VKBASALT=1"
'''


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(CRT, "reshade"))
    ap.add_argument("--preset", action="append")
    args = ap.parse_args()

    params = load_params()
    shaders = os.path.join(args.out, "Shaders")
    presets = os.path.join(args.out, "Presets")
    os.makedirs(shaders, exist_ok=True)
    os.makedirs(presets, exist_ok=True)

    with open(os.path.join(shaders, "monoscope.fx"), "w") as f:
        f.write(FX)
    with open(os.path.join(args.out, "README.md"), "w") as f:
        f.write(readme(params))

    vkb = os.path.join(args.out, "vkBasalt")
    os.makedirs(vkb, exist_ok=True)
    installer = os.path.join(args.out, "install-vkbasalt.sh")
    with open(installer, "w") as f:
        f.write(INSTALL_VKBASALT)
    os.chmod(installer, 0o755)

    names = args.preset or preset_names()
    for name in names:
        with open(os.path.join(CRT, "presets", name + ".json")) as f:
            values = json.load(f).get("params", {})
        with open(os.path.join(presets, name + ".ini"), "w") as f:
            f.write(preset_ini(params, values))
        with open(os.path.join(vkb, name + ".conf"), "w") as f:
            f.write(vkbasalt_conf(params, values, name))

    print("generated ReShade/gamescope pack: %d presets (.ini + vkBasalt "
          ".conf) -> %s" % (len(names), args.out))
    missing = sum(len(keys) for keys in not_drawn(params).values())
    print("the .fx draws %d of %d parameters; README.md names the others"
          % (len(params) - missing, len(params)))


if __name__ == "__main__":
    main()
