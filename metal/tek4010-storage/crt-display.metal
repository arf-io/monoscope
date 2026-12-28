#pragma clang diagnostic ignored "-Wmissing-prototypes"

#include <metal_stdlib>
#include <simd/simd.h>

using namespace metal;

struct PowerEnv
{
    float hSpan;
    float vSpan;
    float light;
    float focusMul;
    float thermal;
    float roll;
    float skew;
    float degauss;
    float lit;
    float offSpan;
    float load;
};

struct GhostCrtUniforms
{
    float4 iResolution;
    float iTime;
    float iTimeDelta;
    int iFrame;
    float _pad0;
    float crt_brightness;
    float crt_contrast;
    float crt_focus;
    float crt_g2_screen;
    float crt_tint;
    float crt_saturation;
    float crt_color_temp;
    float crt_tube_gamma;
    float crt_geom_mode;
    float crt_curve_look;
    float crt_curve_radius;
    float crt_corner_radius;
    float crt_bezel;
    float crt_h_size;
    float crt_v_size;
    float crt_h_pos;
    float crt_v_pos;
    float crt_pincushion;
    float crt_trapezoid;
    float crt_parallelogram;
    float crt_rotation;
    float crt_overscan;
    float crt_scan_lines;
    float crt_scan_min_width;
    float crt_scan_bloom;
    float crt_h_bandwidth;
    float crt_interlace;
    float crt_misconvergence;
    float crt_mask_type;
    float crt_mask_triads;
    float crt_mask_strength;
    float crt_mask_fade;
    float crt_damper_wires;
    float crt_phosphor;
    float crt_color_mix;
    float crt_persistence;
    float crt_trail_tint;
    float crt_cursor_overdrive;
    float crt_era;
    float crt_warmup_time_scale;
    float crt_v_hold;
    float crt_h_hold;
    float crt_hum_amp;
    float crt_hum_period;
    float crt_emi_wobble;
    float crt_hv_breathing;
    float crt_abl;
    float crt_halation;
    float crt_diffusion;
    float crt_glass_tint;
    float crt_noise;
    float crt_retrace_lines;
    float crt_flicker;
    float crt_burnin_rate;
    float crt_burnin_visibility;
    float crt_burnin_vintage;
    float crt_vector_trace;
    float crt_vector_mode;
    float crt_vector_beam_core;
    float crt_vector_beam_halo;
    float crt_vector_halo_detail;
    float crt_vector_dot_gain;
    float crt_vector_edge_threshold;
    float crt_vector_flicker;
    float crt_vector_grain;
    float crt_radar_overlay;
    float crt_radar_sweep;
    float crt_radar_sweep_rate;
    float crt_power_on;
    float crt_power_nonce;
    float crt_degauss_nonce;
    float crt_debug_state;
    float crt_dvst_auto_erase;
    float crt_dvst_hold_dim;
    float crt_dvst_orange_refresh;
    float crt_dvst_write_rate;
    float crt_erase_nonce;
    float crt_post_test;
    float crt_smooth_scroll;
    float crt_smooth_cell_px;
    float crt_rolling_scan;
    float crt_rolling_gain;
    float crt_scan_rate;
    float crt_pdp_dither;
    float crt_pdp_contour;
    float crt_pdp_black_floor;
    float crt_power_light;
    float crt_power_rise;
    float crt_power_off;
    float crt_power_glow;
    float crt_auto_degauss;
    float crt_tube_age;
    float crt_power_start;
};

struct monoscope_crt_display_out
{
    float4 FragColor [[color(0)]];
};

static inline __attribute__((always_inline))
float4 _CRT_SAMPLE(texture2d<float> t, sampler tSmplr, thread const float2& uv)
{
    return t.sample(tSmplr, float2(uv.x, 1.0 - uv.y));
}

static inline __attribute__((always_inline))
PowerEnv powerEnvelope(thread const float& warm, thread const float& powerState, constant GhostCrtUniforms& gcu, texture2d<float> previousPassTexture, sampler previousPassTextureSmplr)
{
    float2 res = gcu.iResolution.xy;
    float2 param = float2(6.5, 0.5) / res;
    float4 p6 = _CRT_SAMPLE(previousPassTexture, previousPassTextureSmplr, param);
    float2 param_1 = float2(7.5, 0.5) / res;
    float4 p7 = _CRT_SAMPLE(previousPassTexture, previousPassTextureSmplr, param_1);
    PowerEnv e;
    e.hSpan = fast::max(p6.x, 0.0500000007450580596923828125);
    e.vSpan = fast::max(p6.y, 0.0500000007450580596923828125);
    e.light = p6.z;
    e.focusMul = fast::max(p6.w, 1.0);
    e.roll = p7.x;
    e.skew = p7.y;
    e.degauss = p7.z;
    bool on = powerState > 0.5;
    float _296;
    if (on)
    {
        _296 = p7.w;
    }
    else
    {
        _296 = 0.0;
    }
    e.lit = _296;
    float _306;
    if (on)
    {
        _306 = 1.0;
    }
    else
    {
        _306 = p7.w;
    }
    e.offSpan = _306;
    float _316;
    if (on)
    {
        _316 = p6.z;
    }
    else
    {
        _316 = 1.0;
    }
    e.load = _316;
    e.thermal = 1.0 - (0.25 * exp(((-3.0) * warm) / fast::max(300.0 * gcu.crt_warmup_time_scale, 1.0)));
    return e;
}

static inline __attribute__((always_inline))
float2 warpToContent(thread float2& p, thread const PowerEnv& env, thread const float& apl, thread const float& dgWobble, constant GhostCrtUniforms& gcu)
{
    float rc = cos(gcu.crt_rotation);
    float rs = sin(gcu.crt_rotation);
    p = float2x2(float2(rc, -rs), float2(rs, rc)) * p;
    p.x += ((gcu.crt_parallelogram + env.skew) * p.y);
    p.x *= (1.0 + (gcu.crt_trapezoid * p.y));
    float w = 1.0 / fast::max(gcu.crt_curve_radius, 1.0);
    float wx = 0.180000007152557373046875 * w;
    float wy = 0.23999999463558197021484375 * w;
    p *= float2(1.0 + ((wx * p.y) * p.y), 1.0 + ((wy * p.x) * p.x));
    p.x *= (1.0 + ((gcu.crt_pincushion * ((p.y * p.y) - 0.5)) * 2.0));
    float breathe = 1.0 + (((gcu.crt_hv_breathing * 0.0599999986588954925537109375) * apl) * env.load);
    p.x += ((dgWobble * 0.006000000052154064178466796875) * sin(gcu.iTime * 61.0));
    p.y += ((dgWobble * 0.0040000001899898052215576171875) * sin((gcu.iTime * 47.0) + 1.7000000476837158203125));
    float2 span = float2(gcu.crt_h_size * env.hSpan, gcu.crt_v_size * env.vSpan);
    span *= (breathe * (1.0 + gcu.crt_overscan));
    p /= fast::max(span, float2(9.9999997473787516355514526367188e-05));
    p -= (float2(gcu.crt_h_pos, gcu.crt_v_pos) * 2.0);
    return (p * 0.5) + float2(0.5);
}

static inline __attribute__((always_inline))
float4 stateAt(thread float2& uv, constant GhostCrtUniforms& gcu, texture2d<float> previousPassTexture, sampler previousPassTextureSmplr)
{
    float2 res = gcu.iResolution.xy;
    uv.y = fast::max(uv.y, 2.5 / res.y);
    float2 param = uv;
    return _CRT_SAMPLE(previousPassTexture, previousPassTextureSmplr, param);
}

static inline __attribute__((always_inline))
float burnEfficiency(thread const float2& cuv, thread const float& dose, constant GhostCrtUniforms& gcu)
{
    float wear = (1.53799998760223388671875 * dose) / (1.0 + (0.53799998760223388671875 * dose));
    if (false)
    {
        float rows = 24.0;
        float rowPh = fract(cuv.y * rows);
        float rowGhost = smoothstep(0.1500000059604644775390625, 0.5, rowPh) * smoothstep(0.85000002384185791015625, 0.5, rowPh);
        float rowWeight = (0.3499999940395355224609375 + (0.64999997615814208984375 * step(cuv.y, 1.0 / rows))) + (0.449999988079071044921875 * step(1.0 - (1.0 / rows), cuv.y));
        float margin = smoothstep(0.100000001490116119384765625, 0.0199999995529651641845703125, cuv.x) * 0.5;
        float2 c = cuv - float2(0.5);
        float panel = exp((-dot(c * float2(1.0, 1.39999997615814208984375), c * float2(1.0, 1.39999997615814208984375))) * 2.2000000476837158203125) * 0.4000000059604644775390625;
        float vintage = fast::clamp((((rowGhost * rowWeight) * 0.550000011920928955078125) + margin) + panel, 0.0, 1.0);
        wear = fast::max(wear, (vintage * 0.0) * 0.800000011920928955078125);
    }
    return 1.0 - ((0.3499999940395355224609375 * gcu.crt_burnin_visibility) * wear);
}

static inline __attribute__((always_inline))
void mainImage(thread float4& fragColor, thread const float2& fragCoord, thread int& g_contentMode, thread float& g_seq, thread float& g_light, thread float& g_aspect, thread float& g_shiftY, thread float& g_ilOffset, constant GhostCrtUniforms& gcu, texture2d<float> previousPassTexture, sampler previousPassTextureSmplr)
{
    float2 res = gcu.iResolution.xy;
    g_contentMode = 0;
    g_seq = 0.0;
    g_light = 1.0;
    g_aspect = res.x / res.y;
    g_shiftY = 0.0;
    g_ilOffset = 0.0;
    float2 param = float2(0.5) / res;
    float4 sP0 = _CRT_SAMPLE(previousPassTexture, previousPassTextureSmplr, param);
    float2 param_1 = float2(1.5, 0.5) / res;
    float4 sP1 = _CRT_SAMPLE(previousPassTexture, previousPassTextureSmplr, param_1);
    float powerState = sP0.w;
    float warmClock = sP1.x;
    float apl = sP1.y;
    float dgClock = sP1.z;
    float param_2 = warmClock;
    float param_3 = powerState;
    PowerEnv env = powerEnvelope(param_2, param_3, gcu, previousPassTexture, previousPassTextureSmplr);
    float dgWobble = fast::max(exp((-dgClock) / 0.449999988079071044921875) * step(dgClock, 2.5), env.degauss);
    float2 pD = ((fragCoord / res) * 2.0) - float2(1.0);
    float2 param_4 = pD;
    PowerEnv param_5 = env;
    float param_6 = apl;
    float param_7 = 0.0;
    float2 _1672 = warpToContent(param_4, param_5, param_6, param_7, gcu);
    float2 cuvD = _1672;
    bool _1675 = cuvD.x < 0.0;
    bool _1682;
    if (!_1675)
    {
        _1682 = cuvD.x > 1.0;
    }
    else
    {
        _1682 = _1675;
    }
    bool _1689;
    if (!_1682)
    {
        _1689 = cuvD.y < 0.0;
    }
    else
    {
        _1689 = _1682;
    }
    bool _1696;
    if (!_1689)
    {
        _1696 = cuvD.y > 1.0;
    }
    else
    {
        _1696 = _1689;
    }
    if (_1696)
    {
        fragColor = float4(float3((0.00289999996311962604522705078125 * gcu.crt_glass_tint) * gcu.crt_glass_tint), 1.0);
        return;
    }
    cuvD.y = fast::max(cuvD.y, 2.5 / res.y);
    float2 px = float2(1.0) / res;
    float2 param_8 = cuvD;
    float4 _1727 = stateAt(param_8, gcu, previousPassTexture, previousPassTextureSmplr);
    float2 param_9 = cuvD + float2(px.x, 0.0);
    float4 _1735 = stateAt(param_9, gcu, previousPassTexture, previousPassTextureSmplr);
    float2 param_10 = cuvD - float2(px.x, 0.0);
    float4 _1744 = stateAt(param_10, gcu, previousPassTexture, previousPassTextureSmplr);
    float2 param_11 = cuvD + float2(0.0, px.y);
    float4 _1753 = stateAt(param_11, gcu, previousPassTexture, previousPassTextureSmplr);
    float2 param_12 = cuvD - float2(0.0, px.y);
    float4 _1762 = stateAt(param_12, gcu, previousPassTexture, previousPassTextureSmplr);
    float4 s = ((((_1727 * 0.4000000059604644775390625) + (_1735 * 0.1500000059604644775390625)) + (_1744 * 0.1500000059604644775390625)) + (_1753 * 0.1500000059604644775390625)) + (_1762 * 0.1500000059604644775390625);
    float halo = 0.0;
    for (int i = 0; i < 4; i++)
    {
        float a = (float(i) * 1.57079994678497314453125) + 0.785399973392486572265625;
        float2 param_13 = cuvD + ((float2(cos(a), sin(a)) * 6.0) * px);
        float4 _1792 = stateAt(param_13, gcu, previousPassTexture, previousPassTextureSmplr);
        halo += _1792.y;
    }
    halo *= 0.25;
    float3 emitted = ((((float3(0.0320000015199184417724609375, 0.37999999523162841796875, 0.0199999995529651641845703125) * fast::clamp(s.x, 0.0, 1.2000000476837158203125)) * 0.5) + ((float3(0.660000026226043701171875, 1.0, 0.550000011920928955078125) * s.y) * 0.2199999988079071044921875)) + ((float3(0.660000026226043701171875, 1.0, 0.550000011920928955078125) * halo) * 0.180000007152557373046875)) + ((float3(0.0320000015199184417724609375, 0.37999999523162841796875, 0.0199999995529651641845703125) * s.z) * 0.5);
    emitted += float3(0.001760000013746321201324462890625, 0.0208999998867511749267578125, 0.0010999999940395355224609375);
    float idle = gcu.iTime - gcu.iTime;
    if (idle > 90.0)
    {
        emitted *= mix(1.0, 0.125, smoothstep(90.0, 93.0, idle));
    }
    float2 param_14 = cuvD;
    float param_15 = s.w;
    emitted *= burnEfficiency(param_14, param_15, gcu);
    emitted *= ((env.light * env.thermal) * gcu.crt_glass_tint);
    float rEdgeD = length(pD);
    emitted *= (1.0 - (gcu.crt_bezel * smoothstep(0.819999992847442626953125, 1.12000000476837158203125, rEdgeD)));
    float2 qD = abs(pD) - float2(1.0 - gcu.crt_corner_radius);
    float cdD = (length(fast::max(qD, float2(0.0))) + fast::min(fast::max(qD.x, qD.y), 0.0)) - gcu.crt_corner_radius;
    float cmD = 1.0 - smoothstep(-0.0040000001899898052215576171875, 0.00200000009499490261077880859375, cdD);
    emitted *= cmD;
    emitted += float3(((0.00289999996311962604522705078125 * gcu.crt_glass_tint) * gcu.crt_glass_tint) * cmD);
    fragColor = float4(fast::max(emitted, float3(0.0)), 1.0);
}

fragment monoscope_crt_display_out monoscope_crt_display(constant GhostCrtUniforms& gcu [[buffer(0)]], texture2d<float> previousPassTexture [[texture(2)]], sampler previousPassTextureSmplr [[sampler(2)]], float4 gl_FragCoord [[position]])
{
    monoscope_crt_display_out out = {};
    int g_contentMode = 0;
    float g_seq = 0.0;
    float g_light = 1.0;
    float g_aspect = 1.33000004291534423828125;
    float g_shiftY = 0.0;
    float g_ilOffset = 0.0;
    float2 _crtFragCoord = float2(gl_FragCoord.x, gcu.iResolution.y - gl_FragCoord.y);
    float2 param_1 = _crtFragCoord;
    float4 param;
    mainImage(param, param_1, g_contentMode, g_seq, g_light, g_aspect, g_shiftY, g_ilOffset, gcu, previousPassTexture, previousPassTextureSmplr);
    out.FragColor = param;
    float3 linear = fast::clamp(out.FragColor.xyz, float3(0.0), float3(1.0));
    float3 lo = linear * 12.9200000762939453125;
    float3 hi = (powr(linear, float3(0.4166666567325592041015625)) * 1.05499994754791259765625) - float3(0.054999999701976776123046875);
    float3 _2451 = mix(lo, hi, step(float3(0.003130800090730190277099609375), linear));
    out.FragColor.x = _2451.x;
    out.FragColor.y = _2451.y;
    out.FragColor.z = _2451.z;
    out.FragColor.w = 1.0;
    return out;
}
