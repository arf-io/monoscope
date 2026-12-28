#pragma clang diagnostic ignored "-Wmissing-prototypes"

#include <metal_stdlib>
#include <simd/simd.h>

using namespace metal;

// Implementation of the GLSL mod() function, which is slightly different than Metal fmod()
template<typename Tx, typename Ty>
inline Tx mod(Tx x, Ty y)
{
    return x - y * floor(x / y);
}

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
    float _299;
    if (on)
    {
        _299 = p7.w;
    }
    else
    {
        _299 = 0.0;
    }
    e.lit = _299;
    float _309;
    if (on)
    {
        _309 = 1.0;
    }
    else
    {
        _309 = p7.w;
    }
    e.offSpan = _309;
    float _319;
    if (on)
    {
        _319 = p6.z;
    }
    else
    {
        _319 = 1.0;
    }
    e.load = _319;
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
float vHoldRoll(thread float& y, thread const float& extraRoll, constant GhostCrtUniforms& gcu)
{
    float beat = gcu.crt_v_hold;
    float phase = extraRoll;
    float u = beat / 0.1500000059604644775390625;
    if (abs(u) <= 1.0)
    {
        phase += (0.5 * u);
    }
    else
    {
        float slip = 0.1500000059604644775390625 * sqrt((u * u) - 1.0);
        float t = gcu.iTime * slip;
        float crawl = t + (0.2199999988079071044921875 * sin((t * 2.0) * 3.1415927410125732421875));
        phase += (sign(u) * (0.5 + fract(crawl)));
    }
    if (phase == 0.0)
    {
        return 1.0;
    }
    y = fract(y - phase);
    float d = fast::min(abs(y - 1.0), y);
    float bar = smoothstep(0.0, 0.07500000298023223876953125, d);
    if (beat == 0.0)
    {
        bar = fast::max(bar, 1.0 - smoothstep(0.0, 0.039999999105930328369140625, fast::min(extraRoll, 1.0 - extraRoll)));
    }
    return mix(0.0500000007450580596923828125, 1.0, bar);
}

static inline __attribute__((always_inline))
float hHoldTear(thread float& x, thread const float& y, constant GhostCrtUniforms& gcu)
{
    float df = gcu.crt_h_hold;
    if (df == 0.0)
    {
        return 1.0;
    }
    float u = df / 45.0;
    float shift;
    float shear;
    if (abs(u) <= 1.0)
    {
        shift = 0.5 * u;
        shear = 0.0;
    }
    else
    {
        float slip = 45.0 * sqrt((u * u) - 1.0);
        shear = slip / 15734.0;
        shift = (sign(u) * 0.5) + fract((gcu.iTime * slip) * 0.0199999995529651641845703125);
    }
    shift = fract(shift + ((y * float(int(gcu.crt_scan_lines))) * shear));
    x = fract(x - shift);
    float d = fast::min(abs(x - 1.0), x);
    float bar = smoothstep(0.0, (0.17000000178813934326171875 * fast::min(abs(df) / 60.0, 1.0)) + 0.001000000047497451305389404296875, d);
    return mix(0.0599999986588954925537109375, 1.0, bar);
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
float3 contentAt(thread const float2& uv, thread float& g_shiftY, constant GhostCrtUniforms& gcu, texture2d<float> previousPassTexture, sampler previousPassTextureSmplr)
{
    float2 param = float2(uv.x, uv.y - g_shiftY);
    float4 _700 = stateAt(param, gcu, previousPassTexture, previousPassTextureSmplr);
    return _700.xyz;
}

static inline __attribute__((always_inline))
float3 scanSample(thread const float2& cuv, thread const float& focusMul, thread const float& cornerSoft, thread float& g_shiftY, thread float& g_ilOffset, constant GhostCrtUniforms& gcu, texture2d<float> previousPassTexture, sampler previousPassTextureSmplr)
{
    float2 res = gcu.iResolution.xy;
    float lines = float(int(gcu.crt_scan_lines));
    float srcY = (cuv.y * lines) - 0.5;
    srcY += g_ilOffset;
    float y0 = floor(srcY);
    float fy = srcY - y0;
    float aspect = res.x / res.y;
    float sigmaX = (res.x / (gcu.crt_h_bandwidth * aspect)) * 0.449999988079071044921875;
    sigmaX = fast::max((sigmaX * focusMul) * cornerSoft, 0.2800000011920928955078125);
    float pxU = 1.0 / res.x;
    float convPx = gcu.crt_misconvergence * cornerSoft;
    float dR = (-convPx) * pxU;
    float dB = convPx * pxU;
    float3 acc = float3(0.0);
    float3 _922;
    for (int line = -1; line < 3; line++)
    {
        float ly = y0 + float(line);
        float lineV = (ly + 0.5) / lines;
        float edgeFade = smoothstep(-0.039999999105930328369140625, 0.039999999105930328369140625, lineV) * smoothstep(1.03999996185302734375, 0.959999978542327880859375, lineV);
        if (edgeFade < 0.001000000047497451305389404296875)
        {
            continue;
        }
        float dy = srcY - ly;
        float2 param = float2(cuv.x, lineV);
        float3 peek = contentAt(param, g_shiftY, gcu, previousPassTexture, previousPassTextureSmplr);
        float lum = fast::clamp(dot(peek, float3(0.2989999949932098388671875, 0.58700001239776611328125, 0.114000000059604644775390625)), 0.0, 1.5);
        float sigma = ((gcu.crt_scan_min_width * (1.0 + ((gcu.crt_scan_bloom * 1.39999997615814208984375) * powr(lum, 0.62000000476837158203125)))) * focusMul) * cornerSoft;
        float wLine = exp(((-0.5) * (dy / sigma)) * (dy / sigma)) / (sigma * 2.5066282749176025390625);
        float3 lineAcc = float3(0.0);
        float3 lineW = float3(9.9999997473787516355514526367188e-05);
        float tapStep = fast::max(1.0, sigmaX / 3.0);
        float tapReach = (4.5 * sigmaX) + abs(convPx);
        int tapCount = int(fast::clamp(floor(tapReach / tapStep), 1.0, 6.0));
        int _886 = -tapCount;
        for (int i = _886; i <= tapCount; i++)
        {
            float dx = float(i) * tapStep;
            float wx = exp(((-0.5) * (dx / sigmaX)) * (dx / sigmaX));
            float2 tuv = float2(cuv.x + (dx * pxU), lineV);
            if (i == 0)
            {
                _922 = peek;
            }
            else
            {
                float2 param_1 = tuv;
                _922 = contentAt(param_1, g_shiftY, gcu, previousPassTexture, previousPassTextureSmplr);
            }
            float3 s = _922;
            float wxR = exp(((-0.5) * ((dx + convPx) / sigmaX)) * ((dx + convPx) / sigmaX));
            float wxB = exp(((-0.5) * ((dx - convPx) / sigmaX)) * ((dx - convPx) / sigmaX));
            lineAcc += float3(s.x * wxR, s.y * wx, s.z * wxB);
            lineW += float3(wxR, wx, wxB);
        }
        acc += ((lineAcc / lineW) * (edgeFade * wLine));
    }
    return acc;
}

static inline __attribute__((always_inline))
float3 vectorSample(thread const float2& cuv, thread const float& focusMul, thread const float& cornerSoft, thread float& g_shiftY, constant GhostCrtUniforms& gcu, texture2d<float> previousPassTexture, sampler previousPassTextureSmplr)
{
    float2 res = gcu.iResolution.xy;
    float2 px = float2(1.0) / res;
    float sigmaPx = fast::max(((gcu.crt_scan_min_width * 1.7999999523162841796875) * focusMul) * cornerSoft, 0.550000011920928955078125);
    float3 acc = float3(0.0);
    float wsum = 0.0;
    for (int y = -2; y <= 2; y++)
    {
        for (int x = -2; x <= 2; x++)
        {
            float2 d = float2(float(x), float(y));
            float w = exp(((-0.5) * dot(d, d)) / (sigmaPx * sigmaPx));
            float2 param = cuv + (d * px);
            acc += (contentAt(param, g_shiftY, gcu, previousPassTexture, previousPassTextureSmplr) * w);
            wsum += w;
        }
    }
    return acc / float3(fast::max(wsum, 9.9999997473787516355514526367188e-05));
}

static inline __attribute__((always_inline))
float linePulse(thread const float& d, thread const float& width)
{
    return exp(((-0.5) * (d / width)) * (d / width));
}

static inline __attribute__((always_inline))
float angleDelta(thread const float& a, thread const float& b)
{
    return abs(precise::atan2(sin(a - b), cos(a - b)));
}

static inline __attribute__((always_inline))
float3 radarInstrumentLight(thread const float2& cuv, thread const float2& pFace, constant GhostCrtUniforms& gcu)
{
    bool _1101 = gcu.crt_radar_overlay <= 0.0;
    bool _1108;
    if (_1101)
    {
        _1108 = gcu.crt_radar_sweep <= 0.0;
    }
    else
    {
        _1108 = _1101;
    }
    if (_1108)
    {
        return float3(0.0);
    }
    float aspect = gcu.iResolution.x / gcu.iResolution.y;
    float2 p = float2(pFace.x * aspect, pFace.y);
    float r = length(p);
    float a = precise::atan2(p.y, p.x);
    float edge = 1.0 - smoothstep(0.959999978542327880859375, 1.019999980926513671875, r);
    float ring = 0.0;
    for (int i = 1; i <= 4; i++)
    {
        float param = abs(r - (float(i) * 0.20000000298023223876953125));
        float param_1 = 0.002799999900162220001220703125;
        ring = fast::max(ring, linePulse(param, param_1));
    }
    float param_2 = abs(p.x);
    float param_3 = 0.002199999988079071044921875;
    float param_4 = abs(p.y);
    float param_5 = 0.002199999988079071044921875;
    float _cross = fast::max(linePulse(param_2, param_3), linePulse(param_4, param_5)) * smoothstep(0.980000019073486328125, 0.86000001430511474609375, r);
    float tick = 0.0;
    for (int i_1 = 0; i_1 < 12; i_1++)
    {
        float ta = (-3.1415927410125732421875) + ((float(i_1) * 3.1415927410125732421875) / 6.0);
        float param_6 = a;
        float param_7 = ta;
        float ad = angleDelta(param_6, param_7);
        float radial = smoothstep(0.980000019073486328125, 0.920000016689300537109375, r) * smoothstep(0.7799999713897705078125, 0.87999999523162841796875, r);
        float param_8 = ad * fast::max(r, 0.100000001490116119384765625);
        float param_9 = 0.0035000001080334186553955078125;
        tick = fast::max(tick, linePulse(param_8, param_9) * radial);
    }
    float param_10 = r;
    float param_11 = 0.017999999225139617919921875;
    float center = linePulse(param_10, param_11);
    float grid = (fast::clamp((((ring * 0.550000011920928955078125) + (_cross * 0.3499999940395355224609375)) + (tick * 0.800000011920928955078125)) + (center * 0.3499999940395355224609375), 0.0, 1.0) * gcu.crt_radar_overlay) * edge;
    float rpm = fast::max(gcu.crt_radar_sweep_rate, 0.100000001490116119384765625);
    float sweepA = (-1.57079637050628662109375) + ((gcu.iTime * rpm) * 0.10471975803375244140625);
    float param_12 = a;
    float param_13 = sweepA;
    float da = angleDelta(param_12, param_13);
    float param_14 = da * fast::max(r, 0.0500000007450580596923828125);
    float param_15 = 0.00999999977648258209228515625;
    float sweepLine = (linePulse(param_14, param_15) * smoothstep(0.02999999932944774627685546875, 0.100000001490116119384765625, r)) * smoothstep(1.019999980926513671875, 0.920000016689300537109375, r);
    float sweepBloom = ((exp((-da) * 14.0) * smoothstep(0.02999999932944774627685546875, 0.119999997317790985107421875, r)) * smoothstep(1.0, 0.7799999713897705078125, r)) * 0.2199999988079071044921875;
    float sweep = ((sweepLine + sweepBloom) * gcu.crt_radar_sweep) * edge;
    return float3(grid + sweep, (grid * 0.75) + (sweep * 0.4000000059604644775390625), grid * 0.25);
}

static inline __attribute__((always_inline))
float hash12(thread const float2& p)
{
    float3 p3 = fract(p.xyx * 0.103100001811981201171875);
    p3 += float3(dot(p3, p3.yzx + float3(33.3300018310546875)));
    return fract((p3.x + p3.y) * p3.z);
}

static inline __attribute__((always_inline))
float staticOpticalNoise(thread const float2& p)
{
    float2 i = floor(p);
    float2 f = fract(p);
    f = (f * f) * (float2(3.0) - (f * 2.0));
    float2 param = i;
    float a = hash12(param);
    float2 param_1 = i + float2(1.0, 0.0);
    float b = hash12(param_1);
    float2 param_2 = i + float2(0.0, 1.0);
    float c = hash12(param_2);
    float2 param_3 = i + float2(1.0);
    float d = hash12(param_3);
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

static inline __attribute__((always_inline))
float3 glassGlow(thread const float2& cuv, thread float& g_shiftY, constant GhostCrtUniforms& gcu, texture2d<float> previousPassTexture, sampler previousPassTextureSmplr)
{
    bool _1397 = gcu.crt_halation <= 0.0;
    bool _1404;
    if (_1397)
    {
        _1404 = gcu.crt_diffusion <= 0.0;
    }
    else
    {
        _1404 = _1397;
    }
    if (_1404)
    {
        return float3(0.0);
    }
    float2 res = gcu.iResolution.xy;
    float3 tight = float3(0.0);
    float3 wide = float3(0.0);
    float2 param = (cuv * res) / float2(8.0);
    float rot = staticOpticalNoise(param) * 6.283185482025146484375;
    for (int i = 0; i < 12; i++)
    {
        float a = (float(i) * 2.399960041046142578125) + rot;
        float r = sqrt((float(i) + 0.5) / 12.0);
        float2 d = float2(cos(a), sin(a)) * r;
        float2 param_1 = cuv + ((d * (0.01200000010430812835693359375 * res.y)) / res);
        float3 sT = contentAt(param_1, g_shiftY, gcu, previousPassTexture, previousPassTextureSmplr);
        float2 param_2 = cuv + ((d * (0.054999999701976776123046875 * res.y)) / res);
        float3 sW = contentAt(param_2, g_shiftY, gcu, previousPassTexture, previousPassTextureSmplr);
        tight += sT;
        wide += sW;
    }
    tight /= float3(12.0);
    wide /= float3(12.0);
    float wLum = dot(wide, float3(0.2989999949932098388671875, 0.58700001239776611328125, 0.114000000059604644775390625));
    float3 halo = mix(wide, float3(wLum), float3(0.60000002384185791015625));
    return (tight * gcu.crt_diffusion) + (halo * gcu.crt_halation);
}

static inline __attribute__((always_inline))
float3 collapseSpill(thread const float2& pFace, constant GhostCrtUniforms& gcu, texture2d<float> previousPassTexture, sampler previousPassTextureSmplr)
{
    float aspect = gcu.iResolution.x / gcu.iResolution.y;
    float3 acc = float3(0.0);
    for (int i = -10; i <= 10; i++)
    {
        float u = float(i) / 21.0;
        float2 d = float2((pFace.x - (2.0 * u)) * aspect, pFace.y) / float2(0.070000000298023223876953125);
        float2 param = float2(0.5 + u, 0.5);
        float4 _1370 = stateAt(param, gcu, previousPassTexture, previousPassTextureSmplr);
        acc += (_1370.xyz / float3(1.0 + (dot(d, d) * dot(d, d))));
    }
    return acc * (0.0199999995529651641845703125 + (0.25 * gcu.crt_halation));
}

static inline __attribute__((always_inline))
float3 whitePoint(thread float3& c, constant GhostCrtUniforms& gcu)
{
    c = fast::max(float3(dot(c, float3(1.40180003643035888671875, -0.393299996852874755859375, -0.00850000046193599700927734375)), dot(c, float3(-0.034699998795986175537109375, 1.0483000278472900390625, -0.013600000180304050445556640625)), dot(c, float3(-0.024199999868869781494140625, -0.054999999701976776123046875, 1.0792000293731689453125))), float3(0.0));
    float m = (1.0 / gcu.crt_color_temp) - 0.00015384615107905119657516479492188;
    float3 _1719;
    if (m <= 0.0)
    {
        _1719 = mix(float3(1.0), float3(0.846000015735626220703125, 1.01100003719329833984375, 1.34300005435943603515625), float3(fast::min(m / (-4.6319273678818717598915100097656e-05), 1.0)));
    }
    else
    {
        _1719 = mix(float3(1.0), float3(1.17599999904632568359375, 0.976000010967254638671875, 0.72200000286102294921875), float3(fast::min(m / 4.6153847506502643227577209472656e-05, 1.0)));
    }
    float3 gains = _1719;
    return c * gains;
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
float3 maskWeight(thread const float2& fragCoord, constant GhostCrtUniforms& gcu)
{
    float triadPx = fast::max(gcu.iResolution.x / float(int(gcu.crt_mask_triads)), 3.0);
    float dark = 1.0 - gcu.crt_mask_strength;
    float rowH = triadPx * 0.865999996662139892578125;
    float row = floor(fragCoord.y / rowH);
    float xoff = mod(row, 2.0) * 0.5;
    float2 cell = float2((fragCoord.x / triadPx) + xoff, fragCoord.y / rowH);
    float2 f = fract(cell);
    float ph = f.x * 3.0;
    float3 m = float3(dark);
    if (ph < 1.0)
    {
        m.x = 1.0;
    }
    else
    {
        if (ph < 2.0)
        {
            m.y = 1.0;
        }
        else
        {
            m.z = 1.0;
        }
    }
    float dotShape = smoothstep(0.5, 0.319999992847442626953125, abs(f.y - 0.5));
    m = mix(float3(dark * 0.85000002384185791015625), m, float3(dotShape));
    return m;
}

static inline __attribute__((always_inline))
float damperWires(thread const float& v)
{
    return 1.0;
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
    float2 param = float2(4.5, 0.5) / res;
    if (_CRT_SAMPLE(previousPassTexture, previousPassTextureSmplr, param).y < (gcu.crt_scan_rate * 0.949999988079071044921875))
    {
        g_ilOffset = 0.5 * float(gcu.iFrame & 1);
    }
    float2 param_1 = float2(0.5) / res;
    float4 sP0 = _CRT_SAMPLE(previousPassTexture, previousPassTextureSmplr, param_1);
    float2 param_2 = float2(1.5, 0.5) / res;
    float4 sP1 = _CRT_SAMPLE(previousPassTexture, previousPassTextureSmplr, param_2);
    float powerState = sP0.w;
    float warmClock = sP1.x;
    float apl = sP1.y;
    float dgClock = sP1.z;
    float param_3 = warmClock;
    float param_4 = powerState;
    PowerEnv env = powerEnvelope(param_3, param_4, gcu, previousPassTexture, previousPassTextureSmplr);
    float dgWobble = fast::max(exp((-dgClock) / 0.449999988079071044921875) * step(dgClock, 2.5), env.degauss);
    float2 p = ((fragCoord / res) * 2.0) - float2(1.0);
    float2 pFace = p;
    float2 param_5 = p;
    PowerEnv param_6 = env;
    float param_7 = apl;
    float param_8 = dgWobble;
    float2 _1838 = warpToContent(param_5, param_6, param_7, param_8, gcu);
    float2 cuv = _1838;
    if (gcu.crt_emi_wobble > 0.0)
    {
        cuv.x += (((gcu.crt_emi_wobble * 0.00120000005699694156646728515625) * sin((cuv.y * 19.0) + (gcu.iTime * 61.700000762939453125))) * (0.60000002384185791015625 + (0.4000000059604644775390625 * sin(gcu.iTime * 0.730000019073486328125))));
    }
    float syncShade = 1.0;
    if (powerState > 0.5)
    {
        float param_9 = cuv.y;
        float param_10 = env.roll;
        float _1883 = vHoldRoll(param_9, param_10, gcu);
        cuv.y = param_9;
        syncShade = _1883;
        float param_11 = cuv.x;
        float param_12 = cuv.y;
        float _1892 = hHoldTear(param_11, param_12, gcu);
        cuv.x = param_11;
        syncShade *= _1892;
    }
    bool _1899 = cuv.x < 0.0;
    bool _1906;
    if (!_1899)
    {
        _1906 = cuv.x > 1.0;
    }
    else
    {
        _1906 = _1899;
    }
    bool _1913;
    if (!_1906)
    {
        _1913 = cuv.y < 0.0;
    }
    else
    {
        _1913 = _1906;
    }
    bool _1920;
    if (!_1913)
    {
        _1920 = cuv.y > 1.0;
    }
    else
    {
        _1920 = _1913;
    }
    if (_1920)
    {
        fragColor = float4(float3((0.00289999996311962604522705078125 * gcu.crt_glass_tint) * gcu.crt_glass_tint), 1.0);
        return;
    }
    float rEdge = length(pFace);
    float cornerSoft = 1.0 + (0.5 * smoothstep(0.550000011920928955078125, 1.25, rEdge));
    float focusMul = gcu.crt_focus * env.focusMul;
    g_aspect = res.x / res.y;
    float2 param_13 = cuv;
    float param_14 = focusMul;
    float param_15 = cornerSoft;
    float3 light = scanSample(param_13, param_14, param_15, g_shiftY, g_ilOffset, gcu, previousPassTexture, previousPassTextureSmplr);
    if (gcu.crt_vector_trace > 0.0)
    {
        float2 param_16 = cuv;
        float param_17 = focusMul;
        float param_18 = cornerSoft;
        light = mix(light, vectorSample(param_16, param_17, param_18, g_shiftY, gcu, previousPassTexture, previousPassTextureSmplr), float3(fast::clamp(gcu.crt_vector_trace, 0.0, 1.0)));
    }
    float2 param_19 = cuv;
    float2 param_20 = pFace;
    light += (radarInstrumentLight(param_19, param_20, gcu) * env.light);
    if (dgWobble > 0.0030000000260770320892333984375)
    {
        float2 sw = float2((dgWobble * 0.0040000001899898052215576171875) * sin((gcu.iTime * 53.0) + (cuv.y * 9.0)), 0.0);
        float2 param_21 = cuv + sw;
        float4 _2020 = stateAt(param_21, gcu, previousPassTexture, previousPassTextureSmplr);
        light.x = mix(light.x, _2020.x, 0.60000002384185791015625);
        float2 param_22 = cuv - sw;
        float4 _2030 = stateAt(param_22, gcu, previousPassTexture, previousPassTextureSmplr);
        light.z = mix(light.z, _2030.z, 0.60000002384185791015625);
    }
    float2 param_23 = cuv;
    float3 glow = glassGlow(param_23, g_shiftY, gcu, previousPassTexture, previousPassTextureSmplr);
    if (env.offSpan < 0.949999988079071044921875)
    {
        float closed = 1.0 - smoothstep(0.3499999940395355224609375, 0.949999988079071044921875, env.offSpan);
        float inside = 1.0 - smoothstep(env.offSpan, env.offSpan + 0.0599999986588954925537109375, abs(pFace.y));
        float2 param_24 = cuv;
        float4 _2062 = stateAt(param_24, gcu, previousPassTexture, previousPassTextureSmplr);
        light = mix(light, _2062.xyz, float3(closed * inside));
        float2 param_25 = pFace;
        glow = mix(glow, collapseSpill(param_25, gcu, previousPassTexture, previousPassTextureSmplr), float3(1.0 - smoothstep(0.100000001490116119384765625, 0.4000000059604644775390625, env.offSpan)));
    }
    light += glow;
    float g2Lift = fast::max(gcu.crt_g2_screen - 0.550000011920928955078125, 0.0) * 2.2000000476837158203125;
    float retraceAmt = fast::max(g2Lift * 0.100000001490116119384765625, gcu.crt_retrace_lines * 0.14000000059604644775390625);
    if ((g2Lift > 0.0) || (retraceAmt > 0.0))
    {
        float lift = (g2Lift * 0.0500000007450580596923828125) * env.light;
        float ph = fract((cuv.y * 13.0) + (cuv.x * 1.60000002384185791015625));
        float lines = (smoothstep(0.9700000286102294921875, 1.0, ph) * retraceAmt) * env.light;
        light += float3(lift + lines);
    }
    float3 param_26 = light;
    float3 _2139 = whitePoint(param_26, gcu);
    float maskDriveLuma = fast::clamp(dot(_2139, float3(0.2989999949932098388671875, 0.58700001239776611328125, 0.114000000059604644775390625)) / fast::max(env.load, 0.0199999995529651641845703125), 0.0, 1.0);
    light *= (env.thermal * syncShade);
    if (gcu.crt_hum_amp > 0.0)
    {
        float bandY = fract(gcu.iTime / gcu.crt_hum_period);
        float d = abs(fract((cuv.y - bandY) + 0.5) - 0.5);
        float band = exp(((-d) * d) / 0.004999999888241291046142578125);
        light *= (1.0 - (gcu.crt_hum_amp * band));
    }
    light *= (1.0 + (gcu.crt_flicker * sin(60.946895599365234375 * gcu.iTime)));
    if (gcu.crt_noise > 0.0)
    {
        float2 param_27 = fragCoord + float2(fract(gcu.iTime * 7.0) * 331.0);
        float n = hash12(param_27);
        light *= (1.0 + ((gcu.crt_noise * 2.0) * (n - 0.5)));
    }
    float2 param_28 = float2(cuv.x, cuv.y - g_shiftY);
    float4 _2239 = stateAt(param_28, gcu, previousPassTexture, previousPassTextureSmplr);
    float dose = _2239.w;
    float2 param_29 = cuv;
    float param_30 = dose;
    light *= burnEfficiency(param_29, param_30, gcu);
    float3 param_31 = light;
    float3 _2251 = whitePoint(param_31, gcu);
    float3 emitted = _2251;
    float2 param_32 = fragCoord;
    float3 mw = maskWeight(param_32, gcu);
    mw = mix(mw, float3(1.0), float3(gcu.crt_mask_fade * maskDriveLuma));
    float avgT = mix(1.0, 0.3333333432674407958984375 + (0.666666686534881591796875 * (1.0 - gcu.crt_mask_strength)), 1.0);
    emitted *= (mw * mix(1.0, 1.0 / fast::max(avgT, 0.3400000035762786865234375), gcu.crt_mask_strength * 0.85000002384185791015625));
    float param_33 = fragCoord.y / res.y;
    emitted *= damperWires(param_33);
    emitted *= gcu.crt_glass_tint;
    float bezelShade = 1.0 - (gcu.crt_bezel * smoothstep(0.819999992847442626953125, 1.12000000476837158203125, rEdge));
    emitted *= bezelShade;
    float2 q = abs(pFace) - float2(1.0 - gcu.crt_corner_radius);
    float cornerDist = (length(fast::max(q, float2(0.0))) + fast::min(fast::max(q.x, q.y), 0.0)) - gcu.crt_corner_radius;
    float cornerMask = 1.0 - smoothstep(-0.0040000001899898052215576171875, 0.00200000009499490261077880859375, cornerDist);
    emitted *= cornerMask;
    emitted += float3(((0.00289999996311962604522705078125 * gcu.crt_glass_tint) * gcu.crt_glass_tint) * cornerMask);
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
    float3 _2406 = mix(lo, hi, step(float3(0.003130800090730190277099609375), linear));
    out.FragColor.x = _2406.x;
    out.FragColor.y = _2406.y;
    out.FragColor.z = _2406.z;
    out.FragColor.w = 1.0;
    return out;
}
