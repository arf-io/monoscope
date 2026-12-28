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
float4 stateAt(thread float2& uv, constant GhostCrtUniforms& gcu, texture2d<float> previousPassTexture, sampler previousPassTextureSmplr)
{
    float2 res = gcu.iResolution.xy;
    uv.y = fast::max(uv.y, 2.5 / res.y);
    float2 param = uv;
    return _CRT_SAMPLE(previousPassTexture, previousPassTextureSmplr, param);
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
float3 whitePoint(thread const float3& c, constant GhostCrtUniforms& gcu)
{
    float m = (1.0 / gcu.crt_color_temp) - 0.00015384615107905119657516479492188;
    float3 _1698;
    if (m <= 0.0)
    {
        _1698 = mix(float3(1.0), float3(0.846000015735626220703125, 1.01100003719329833984375, 1.34300005435943603515625), float3(fast::min(m / (-4.6319273678818717598915100097656e-05), 1.0)));
    }
    else
    {
        _1698 = mix(float3(1.0), float3(1.17599999904632568359375, 0.976000010967254638671875, 0.72200000286102294921875), float3(fast::min(m / 4.6153847506502643227577209472656e-05, 1.0)));
    }
    float3 gains = _1698;
    return c * gains;
}

static inline __attribute__((always_inline))
float burnEfficiency(thread const float2& cuv, thread const float& dose, constant GhostCrtUniforms& gcu)
{
    float wear = (1.53799998760223388671875 * dose) / (1.0 + (0.53799998760223388671875 * dose));
    if (true)
    {
        float rows = 24.0;
        float rowPh = fract(cuv.y * rows);
        float rowGhost = smoothstep(0.1500000059604644775390625, 0.5, rowPh) * smoothstep(0.85000002384185791015625, 0.5, rowPh);
        float rowWeight = (0.3499999940395355224609375 + (0.64999997615814208984375 * step(cuv.y, 1.0 / rows))) + (0.449999988079071044921875 * step(1.0 - (1.0 / rows), cuv.y));
        float margin = smoothstep(0.100000001490116119384765625, 0.0199999995529651641845703125, cuv.x) * 0.5;
        float2 c = cuv - float2(0.5);
        float panel = exp((-dot(c * float2(1.0, 1.39999997615814208984375), c * float2(1.0, 1.39999997615814208984375))) * 2.2000000476837158203125) * 0.4000000059604644775390625;
        float vintage = fast::clamp((((rowGhost * rowWeight) * 0.550000011920928955078125) + margin) + panel, 0.0, 1.0);
        wear = fast::max(wear, (vintage * 0.100000001490116119384765625) * 0.800000011920928955078125);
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
    float2 pV = ((fragCoord / res) * 2.0) - float2(1.0);
    float2 param_4 = pV;
    PowerEnv param_5 = env;
    float param_6 = apl;
    float param_7 = dgWobble;
    float2 _1795 = warpToContent(param_4, param_5, param_6, param_7, gcu);
    float2 cuvV = _1795;
    if (gcu.crt_emi_wobble > 0.0)
    {
        cuvV.x += (((gcu.crt_emi_wobble * 0.00120000005699694156646728515625) * sin((cuvV.y * 19.0) + (gcu.iTime * 61.700000762939453125))) * (0.60000002384185791015625 + (0.4000000059604644775390625 * sin(gcu.iTime * 0.730000019073486328125))));
    }
    bool _1831 = cuvV.x < 0.0;
    bool _1838;
    if (!_1831)
    {
        _1838 = cuvV.x > 1.0;
    }
    else
    {
        _1838 = _1831;
    }
    bool _1845;
    if (!_1838)
    {
        _1845 = cuvV.y < 0.0;
    }
    else
    {
        _1845 = _1838;
    }
    bool _1852;
    if (!_1845)
    {
        _1852 = cuvV.y > 1.0;
    }
    else
    {
        _1852 = _1845;
    }
    if (_1852)
    {
        fragColor = float4(float3((0.00289999996311962604522705078125 * gcu.crt_glass_tint) * gcu.crt_glass_tint), 1.0);
        return;
    }
    cuvV.y = fast::max(cuvV.y, 2.5 / res.y);
    float rEdgeV = length(pV);
    float cornerSoftV = 1.0 + (0.5 * smoothstep(0.550000011920928955078125, 1.25, rEdgeV));
    float focusMulV = gcu.crt_focus * env.focusMul;
    float2 pxV = float2(1.0) / res;
    float coreSig = fast::max((gcu.crt_vector_beam_core * focusMulV) * cornerSoftV, 0.449999988079071044921875);
    float3 core = float3(0.0);
    float coreG = 0.0;
    float wc = 0.0;
    for (int y = -2; y <= 2; y++)
    {
        for (int x = -2; x <= 2; x++)
        {
            float2 d = float2(float(x), float(y));
            float w = exp(((-0.5) * dot(d, d)) / (coreSig * coreSig));
            float2 param_8 = cuvV + (d * pxV);
            float4 _1946 = stateAt(param_8, gcu, previousPassTexture, previousPassTextureSmplr);
            float4 s = _1946;
            core += (s.xyz * w);
            coreG += (s.y * w);
            wc += w;
        }
    }
    core /= float3(fast::max(wc, 9.9999997473787516355514526367188e-05));
    coreG /= fast::max(wc, 9.9999997473787516355514526367188e-05);
    float2 param_9 = cuvV;
    float4 _1978 = stateAt(param_9, gcu, previousPassTexture, previousPassTextureSmplr);
    float doseV = _1978.w;
    float convPxV = gcu.crt_misconvergence * cornerSoftV;
    if (convPxV > 0.0500000007450580596923828125)
    {
        float2 param_10 = cuvV + float2(convPxV * pxV.x, 0.0);
        float4 _1999 = stateAt(param_10, gcu, previousPassTexture, previousPassTextureSmplr);
        core.x = mix(core.x, _1999.x, 0.699999988079071044921875);
        float2 param_11 = cuvV + float2((-convPxV) * pxV.x, 0.0);
        float4 _2015 = stateAt(param_11, gcu, previousPassTexture, previousPassTextureSmplr);
        core.z = mix(core.z, _2015.z, 0.699999988079071044921875);
    }
    float3 halo = float3(0.0);
    float haloW = 0.0;
    float2 param_12 = fragCoord / float2(8.0);
    float hseed = staticOpticalNoise(param_12);
    for (int r = 0; r < 3; r++)
    {
        for (int s_1 = 0; s_1 < 12; s_1++)
        {
            float j1 = fract((hseed + (float(r) * 0.61803400516510009765625)) + (float(s_1) * 0.38196599483489990234375));
            float j2 = fract(((hseed * 1.61802995204925537109375) + (float(s_1) * 0.754877984523773193359375)) + (float(r) * 0.24697999656200408935546875));
            float rr = (float(r) + j2) / 3.0;
            float rad = (rr * 0.02999999932944774627685546875) * res.y;
            float a = (float(s_1) + j1) * 0.52359879016876220703125;
            float wgt = exp(((-2.0) * rr) * rr);
            float2 d_1 = (float2(cos(a), sin(a)) * rad) / res;
            float2 param_13 = cuvV + d_1;
            float4 _2111 = stateAt(param_13, gcu, previousPassTexture, previousPassTextureSmplr);
            halo += (_2111.xyz * wgt);
            haloW += wgt;
        }
    }
    halo /= float3(fast::max(haloW, 9.9999997473787516355514526367188e-05));
    float3 e3V = core + (halo * gcu.crt_vector_beam_halo);
    float3 param_14 = e3V;
    float3 emittedV = whitePoint(param_14, gcu);
    float lumV = dot(core, float3(0.2989999949932098388671875, 0.58700001239776611328125, 0.114000000059604644775390625));
    emittedV = mix(emittedV, float3(lumV), float3(smoothstep(1.0, 1.7999999523162841796875, lumV) * 0.5));
    emittedV *= (1.0 + ((gcu.crt_vector_flicker * (0.4000000059604644775390625 + (1.60000002384185791015625 * apl))) * sin(60.946895599365234375 * gcu.iTime)));
    if (gcu.crt_noise > 0.0)
    {
        float2 param_15 = fragCoord + float2(fract(gcu.iTime * 7.0) * 331.0);
        float n = hash12(param_15);
        emittedV *= (1.0 + ((gcu.crt_noise * 2.0) * (n - 0.5)));
    }
    float maskDriveLumaV = fast::clamp(dot(emittedV, float3(0.2989999949932098388671875, 0.58700001239776611328125, 0.114000000059604644775390625)) / fast::max(env.load, 0.0199999995529651641845703125), 0.0, 1.0);
    emittedV *= env.thermal;
    float2 param_16 = cuvV;
    float param_17 = doseV;
    emittedV *= burnEfficiency(param_16, param_17, gcu);
    float2 param_18 = fragCoord;
    float3 mwV = maskWeight(param_18, gcu);
    mwV = mix(mwV, float3(1.0), float3(gcu.crt_mask_fade * maskDriveLumaV));
    float avgTV = mix(1.0, 0.3333333432674407958984375 + (0.666666686534881591796875 * (1.0 - gcu.crt_mask_strength)), 1.0);
    emittedV *= (mwV * mix(1.0, 1.0 / fast::max(avgTV, 0.3400000035762786865234375), gcu.crt_mask_strength * 0.85000002384185791015625));
    emittedV *= gcu.crt_glass_tint;
    emittedV *= (1.0 - (gcu.crt_bezel * smoothstep(0.819999992847442626953125, 1.12000000476837158203125, rEdgeV)));
    float2 qV = abs(pV) - float2(1.0 - gcu.crt_corner_radius);
    float cdV = (length(fast::max(qV, float2(0.0))) + fast::min(fast::max(qV.x, qV.y), 0.0)) - gcu.crt_corner_radius;
    float cmV = 1.0 - smoothstep(-0.0040000001899898052215576171875, 0.00200000009499490261077880859375, cdV);
    emittedV *= cmV;
    emittedV += float3(((0.00289999996311962604522705078125 * gcu.crt_glass_tint) * gcu.crt_glass_tint) * cmV);
    fragColor = float4(fast::max(emittedV, float3(0.0)), 1.0);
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
    float3 _2880 = mix(lo, hi, step(float3(0.003130800090730190277099609375), linear));
    out.FragColor.x = _2880.x;
    out.FragColor.y = _2880.y;
    out.FragColor.z = _2880.z;
    out.FragColor.w = 1.0;
    return out;
}
