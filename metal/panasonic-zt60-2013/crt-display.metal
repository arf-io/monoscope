#pragma clang diagnostic ignored "-Wmissing-prototypes"
#pragma clang diagnostic ignored "-Wmissing-braces"

#include <metal_stdlib>
#include <simd/simd.h>

using namespace metal;

template<typename T, uint Num>
struct spvUnsafeArray
{
    T elements[Num ? Num : 1];
    
    thread T& operator [] (size_t pos) thread
    {
        return elements[pos];
    }
    constexpr const thread T& operator [] (size_t pos) const thread
    {
        return elements[pos];
    }
    
    device T& operator [] (size_t pos) device
    {
        return elements[pos];
    }
    constexpr const device T& operator [] (size_t pos) const device
    {
        return elements[pos];
    }
    
    constexpr const constant T& operator [] (size_t pos) const constant
    {
        return elements[pos];
    }
    
    threadgroup T& operator [] (size_t pos) threadgroup
    {
        return elements[pos];
    }
    constexpr const threadgroup T& operator [] (size_t pos) const threadgroup
    {
        return elements[pos];
    }
};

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

constant spvUnsafeArray<float, 16> _1971 = spvUnsafeArray<float, 16>({ 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 });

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
    float _304;
    if (on)
    {
        _304 = p7.w;
    }
    else
    {
        _304 = 0.0;
    }
    e.lit = _304;
    float _314;
    if (on)
    {
        _314 = 1.0;
    }
    else
    {
        _314 = p7.w;
    }
    e.offSpan = _314;
    float _324;
    if (on)
    {
        _324 = p6.z;
    }
    else
    {
        _324 = 1.0;
    }
    e.load = _324;
    e.thermal = 1.0;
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
float3 whitePoint(thread const float3& c, constant GhostCrtUniforms& gcu)
{
    float m = (1.0 / gcu.crt_color_temp) - 0.00015384615107905119657516479492188;
    float3 _1755;
    if (m <= 0.0)
    {
        _1755 = mix(float3(1.0), float3(0.846000015735626220703125, 1.01100003719329833984375, 1.34300005435943603515625), float3(fast::min(m / (-4.6319273678818717598915100097656e-05), 1.0)));
    }
    else
    {
        _1755 = mix(float3(1.0), float3(1.17599999904632568359375, 0.976000010967254638671875, 0.72200000286102294921875), float3(fast::min(m / 4.6153847506502643227577209472656e-05, 1.0)));
    }
    float3 gains = _1755;
    return c * gains;
}

static inline __attribute__((always_inline))
float3 pdpMask(thread const float2& fragCoord, thread const float& driveLuma, constant GhostCrtUniforms& gcu)
{
    float cellW = fast::max(gcu.iResolution.x / float(int(gcu.crt_mask_triads)), 3.0);
    float2 f = fract(fragCoord / float2(fast::max(cellW, 1.0)));
    float hOpen = smoothstep(0.2599999904632568359375, 0.3400000035762786865234375, f.y);
    float sub = fract(f.x * 3.0);
    float vOpen = smoothstep(0.07999999821186065673828125, 0.1599999964237213134765625, sub) * (1.0 - smoothstep(0.839999973773956298828125, 0.920000016689300537109375, sub));
    float ph = floor(f.x * 3.0);
    float3 m = float3(0.0);
    if (ph < 0.5)
    {
        m.x = 1.0;
    }
    else
    {
        if (ph < 1.5)
        {
            m.y = 1.0;
        }
        else
        {
            m.z = 1.0;
        }
    }
    float3 open = (m * hOpen) * vOpen;
    float strength = gcu.crt_mask_strength * (1.0 - (gcu.crt_mask_fade * driveLuma));
    return mix(float3(1.0), open * 2.0, float3(strength));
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
    float2 pP = ((fragCoord / res) * 2.0) - float2(1.0);
    float2 param_4 = pP;
    PowerEnv param_5 = env;
    float param_6 = apl;
    float param_7 = 0.0;
    float2 _1850 = warpToContent(param_4, param_5, param_6, param_7, gcu);
    float2 cuvP = _1850;
    bool _1853 = cuvP.x < 0.0;
    bool _1860;
    if (!_1853)
    {
        _1860 = cuvP.x > 1.0;
    }
    else
    {
        _1860 = _1853;
    }
    bool _1867;
    if (!_1860)
    {
        _1867 = cuvP.y < 0.0;
    }
    else
    {
        _1867 = _1860;
    }
    bool _1874;
    if (!_1867)
    {
        _1874 = cuvP.y > 1.0;
    }
    else
    {
        _1874 = _1867;
    }
    if (_1874)
    {
        fragColor = float4(0.00200000009499490261077880859375, 0.00200000009499490261077880859375, 0.00200000009499490261077880859375, 1.0);
        return;
    }
    cuvP.y = fast::max(cuvP.y, 2.5 / res.y);
    float2 param_8 = cuvP;
    float4 s = _CRT_SAMPLE(previousPassTexture, previousPassTextureSmplr, param_8);
    float3 lightP = s.xyz;
    float3 floorC = float3(1.0, 0.85000002384185791015625, 0.60000002384185791015625) * gcu.crt_pdp_black_floor;
    lightP = fast::max(lightP, floorC * env.light);
    if (gcu.crt_pdp_dither > 0.0)
    {
        float lum = dot(lightP, float3(0.2989999949932098388671875, 0.58700001239776611328125, 0.114000000059604644775390625));
        if (lum < 0.0500000007450580596923828125)
        {
            float cellW = fast::max(res.x / float(int(gcu.crt_mask_triads)), 3.0);
            float2 cell = floor(fragCoord / float2(fast::max(cellW, 1.0)));
            int bi = int(mod(cell.x + (mod(float(gcu.iFrame / 2), 2.0) * 2.0), 4.0)) + (4 * int(mod(cell.y + mod(float(gcu.iFrame / 4), 2.0), 4.0)));
            float thresh = (_1971[bi] + 0.5) / 16.0;
            float lsb = 0.008000000379979610443115234375 * gcu.crt_pdp_dither;
            float q = (floor(lum / lsb) + step(thresh, fract(lum / lsb))) * lsb;
            lightP *= (q / fast::max(lum, 9.9999997473787516355514526367188e-06));
        }
    }
    float3 param_9 = lightP;
    float3 emittedP = whitePoint(param_9, gcu);
    float maskDriveLumaP = fast::clamp(dot(emittedP, float3(0.2989999949932098388671875, 0.58700001239776611328125, 0.114000000059604644775390625)) / fast::max(env.load, 0.0199999995529651641845703125), 0.0, 1.0);
    emittedP *= env.thermal;
    float2 param_10 = fragCoord;
    float param_11 = maskDriveLumaP;
    emittedP *= pdpMask(param_10, param_11, gcu);
    float2 param_12 = cuvP;
    float param_13 = s.w;
    emittedP *= burnEfficiency(param_12, param_13, gcu);
    emittedP *= (1.0 + (((gcu.crt_flicker * 2.0) * sin(60.946895599365234375 * gcu.iTime)) * smoothstep(0.1500000059604644775390625, 0.449999988079071044921875, dot(emittedP, float3(0.2989999949932098388671875, 0.58700001239776611328125, 0.114000000059604644775390625)))));
    emittedP *= gcu.crt_glass_tint;
    float2 qP = abs(pP) - float2(1.0 - gcu.crt_corner_radius);
    float cdP = (length(fast::max(qP, float2(0.0))) + fast::min(fast::max(qP.x, qP.y), 0.0)) - gcu.crt_corner_radius;
    float cmP = 1.0 - smoothstep(-0.0040000001899898052215576171875, 0.00200000009499490261077880859375, cdP);
    emittedP *= (cmP * (1.0 - (gcu.crt_bezel * smoothstep(0.85000002384185791015625, 1.12000000476837158203125, length(pP)))));
    fragColor = float4(fast::max(emittedP, float3(0.0)), 1.0);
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
    float3 _2683 = mix(lo, hi, step(float3(0.003130800090730190277099609375), linear));
    out.FragColor.x = _2683.x;
    out.FragColor.y = _2683.y;
    out.FragColor.z = _2683.z;
    out.FragColor.w = 1.0;
    return out;
}
