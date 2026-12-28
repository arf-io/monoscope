#pragma clang diagnostic ignored "-Wmissing-prototypes"

#include <metal_stdlib>
#include <simd/simd.h>

using namespace metal;

// Implementation of the GLSL radians() function
template<typename T>
inline T radians(T d)
{
    return d * T(0.01745329251);
}

struct PowerOn
{
    float tLight;
    float tRise;
    float3 gun;
    float h;
    float v;
    float focus;
    float roll;
    float skew;
};

struct PowerOff
{
    float2 span;
    float beam;
    float wash;
    float spot;
    float ember;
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

struct monoscope_phosphor_state_out
{
    float4 FragColor [[color(0)]];
};

static inline __attribute__((always_inline))
float lightDelta(constant GhostCrtUniforms& gcu)
{
    return fast::clamp(gcu.iTimeDelta, 0.0, 0.100000001490116119384765625);
}

static inline __attribute__((always_inline))
float clockDelta(constant GhostCrtUniforms& gcu)
{
    return fast::clamp(gcu.iTimeDelta, 0.0, 0.100000001490116119384765625);
}

static inline __attribute__((always_inline))
float4 _CRT_SAMPLE(texture2d<float> t, sampler tSmplr, thread const float2& uv)
{
    return t.sample(tSmplr, float2(uv.x, 1.0 - uv.y));
}

static inline __attribute__((always_inline))
float advanceClock(thread const float& t, thread const float& dt, constant GhostCrtUniforms& gcu)
{
    float sum = fast::clamp(t + dt, 0.0, 4000.0);
    float q = exp2(floor(log2(fast::max(sum, 9.9999997473787516355514526367188e-05))) - 10.0);
    float steps = floor((sum / q) + fract(float(gcu.iFrame & 4095) * 0.61803400516510009765625));
    return (steps + 0.25) * q;
}

static inline __attribute__((always_inline))
float tubeAge(constant GhostCrtUniforms& gcu)
{
    float _684;
    if (gcu.crt_tube_age >= 0.0)
    {
        _684 = fast::clamp(gcu.crt_tube_age, 0.0, 1.0);
    }
    else
    {
        _684 = 1.0 - smoothstep(1.5, 2.599999904632568359375, gcu.crt_curve_radius);
    }
    return _684;
}

static inline __attribute__((always_inline))
float tubeWear()
{
    return 0.100000001490116119384765625;
}

static inline __attribute__((always_inline))
float hash12(thread const float2& p)
{
    float3 p3 = fract(p.xyx * 0.103100001811981201171875);
    p3 += float3(dot(p3, p3.yzx + float3(33.3300018310546875)));
    return fract((p3.x + p3.y) * p3.z);
}

static inline __attribute__((always_inline))
float setHash(thread const float& salt, constant GhostCrtUniforms& gcu)
{
    float2 param = float2((gcu.crt_h_bandwidth * 0.1369999945163726806640625) + (gcu.crt_curve_radius * 3.099999904632568359375), (gcu.crt_glass_tint * 57.0) + salt);
    return hash12(param);
}

static inline __attribute__((always_inline))
PowerOn powerOnAt(thread const float& t, thread const float& nonce, constant GhostCrtUniforms& gcu)
{
    float ws = gcu.crt_warmup_time_scale;
    float age = tubeAge(gcu);
    float wear = tubeWear();
    float2 param = float2(nonce, 11.69999980926513671875);
    float jit = 0.920000016689300537109375 + (0.1599999964237213134765625 * hash12(param));
    float lag = 0.0;
    PowerOn s;
    s.h = 1.0;
    s.v = 1.0;
    s.focus = 1.0;
    s.roll = 0.0;
    s.skew = 0.0;
    s.tLight = ((7.0 + (5.0 * wear)) * ws) * jit;
    s.tRise = (5.0 + (6.0 * wear)) * ws;
    lag = 0.3499999940395355224609375;
    if (gcu.crt_power_light > 0.0)
    {
        s.tLight = (gcu.crt_power_light * ws) * jit;
    }
    if (gcu.crt_power_rise > 0.0)
    {
        s.tRise = gcu.crt_power_rise * ws;
    }
    float k = (t - s.tLight) / fast::max(s.tRise, 0.001000000047497451305389404296875);
    lag += (0.4000000059604644775390625 * wear);
    float param_1 = 1.0;
    float param_2 = 2.0;
    float param_3 = 3.0;
    float3 late = float3(setHash(param_1, gcu), setHash(param_2, gcu), setHash(param_3, gcu)) * lag;
    s.gun = smoothstep(late, float3(1.0), float3(k));
    k = fast::clamp(k, 0.0, 1.0);
    float settle = 1.0 - k;
    s.focus = 1.0 + ((0.699999988079071044921875 * settle) * settle);
    float _843 = 1.0 + ((0.039999999105930328369140625 * gcu.crt_hv_breathing) * settle);
    s.v = _843;
    s.h = _843;
    return s;
}

static inline __attribute__((always_inline))
float3 fetchContent(thread const float2& uv, texture2d<float> contentTexture, sampler contentTextureSmplr)
{
    float2 param = uv;
    float4 t = _CRT_SAMPLE(contentTexture, contentTextureSmplr, param);
    return t.xyz / float3(fast::max(t.w, 0.001000000047497451305389404296875));
}

static inline __attribute__((always_inline))
float vecLuma(thread const float2& uv, texture2d<float> contentTexture, sampler contentTextureSmplr)
{
    float2 param = uv;
    return dot(fetchContent(param, contentTexture, contentTextureSmplr), float3(0.2989999949932098388671875, 0.58700001239776611328125, 0.114000000059604644775390625));
}

static inline __attribute__((always_inline))
float measureVectorDensity(constant GhostCrtUniforms& gcu, texture2d<float> contentTexture, sampler contentTextureSmplr)
{
    float d = 0.0;
    for (int y = 0; y < 4; y++)
    {
        for (int x = 0; x < 4; x++)
        {
            float2 uv = (float2(float(x), float(y)) + float2(0.5)) / float2(4.0);
            float2 param = uv;
            d += step(gcu.crt_vector_edge_threshold, vecLuma(param, contentTexture, contentTextureSmplr));
        }
    }
    return d / 16.0;
}

static inline __attribute__((always_inline))
float autoDegauss(thread const float& seq, thread const float& kept, constant GhostCrtUniforms& gcu)
{
    float fitted = 1.0;
    return (fitted * kept) * exp((-seq) / fast::max(1.10000002384185791015625 * gcu.crt_warmup_time_scale, 0.001000000047497451305389404296875));
}

static inline __attribute__((always_inline))
PowerOff powerOffAt(thread float& t, thread const float& nonce, constant GhostCrtUniforms& gcu)
{
    float age = tubeAge(gcu);
    float2 param = float2(nonce, 7.900000095367431640625);
    float jit = 0.87999999523162841796875 + (0.23999999463558197021484375 * hash12(param));
    t /= jit;
    PowerOff s;
    s.span = float2(1.0);
    s.beam = 1.0;
    s.wash = 0.0;
    s.spot = 0.006000000052154064178466796875;
    s.ember = 0.0;
    s.span = float2(exp(((-t) * t) / 0.0599999986588954925537109375));
    s.beam = 1.0 - smoothstep(0.0, 0.0599999986588954925537109375, t);
    s.ember = (0.5 * age) * exp((-t) / (0.60000002384185791015625 * gcu.crt_power_glow));
    return s;
}

static inline __attribute__((always_inline))
float3 adjustChroma(thread const float3& c, constant GhostCrtUniforms& gcu)
{
    float3 yiq = float3x3(float3(0.2989999949932098388671875, 0.596000015735626220703125, 0.2109999954700469970703125), float3(0.58700001239776611328125, -0.273999989032745361328125, -0.5230000019073486328125), float3(0.114000000059604644775390625, -0.3219999969005584716796875, 0.3120000064373016357421875)) * c;
    float a = radians(gcu.crt_tint);
    float ca = cos(a);
    float sa = sin(a);
    float3 _380 = yiq;
    float2 _386 = (float2x2(float2(ca, -sa), float2(sa, ca)) * _380.yz) * gcu.crt_saturation;
    yiq.y = _386.x;
    yiq.z = _386.y;
    return float3x3(float3(1.0), float3(0.95599997043609619140625, -0.272000014781951904296875, -1.10599994659423828125), float3(0.620999991893768310546875, -0.647000014781951904296875, 1.70299994945526123046875)) * yiq;
}

static inline __attribute__((always_inline))
float3 signalToDrive(thread const float3& linearContent, constant GhostCrtUniforms& gcu)
{
    float3 signal = powr(fast::max(linearContent, float3(0.0)), float3(0.4545454680919647216796875));
    float3 param = signal;
    signal = (adjustChroma(param, gcu) * gcu.crt_contrast) + float3(gcu.crt_brightness);
    signal = fast::clamp(signal, float3(0.0), float3(1.39999997615814208984375));
    return powr(signal, float3(gcu.crt_tube_gamma));
}

static inline __attribute__((always_inline))
float vecBeamMask(thread const float2& uv, thread const float2& res, constant GhostCrtUniforms& gcu, texture2d<float> contentTexture, sampler contentTextureSmplr)
{
    float2 px = float2(1.0) / res;
    float2 param = uv + (px * float2(-1.0));
    float l00 = vecLuma(param, contentTexture, contentTextureSmplr);
    float2 param_1 = uv + (px * float2(0.0, -1.0));
    float l10 = vecLuma(param_1, contentTexture, contentTextureSmplr);
    float2 param_2 = uv + (px * float2(1.0, -1.0));
    float l20 = vecLuma(param_2, contentTexture, contentTextureSmplr);
    float2 param_3 = uv + (px * float2(-1.0, 0.0));
    float l01 = vecLuma(param_3, contentTexture, contentTextureSmplr);
    float2 param_4 = uv + (px * float2(1.0, 0.0));
    float l21 = vecLuma(param_4, contentTexture, contentTextureSmplr);
    float2 param_5 = uv + (px * float2(-1.0, 1.0));
    float l02 = vecLuma(param_5, contentTexture, contentTextureSmplr);
    float2 param_6 = uv + (px * float2(0.0, 1.0));
    float l12 = vecLuma(param_6, contentTexture, contentTextureSmplr);
    float2 param_7 = uv + (px * float2(1.0));
    float l22 = vecLuma(param_7, contentTexture, contentTextureSmplr);
    float gx = ((l20 + (2.0 * l21)) + l22) - ((l00 + (2.0 * l01)) + l02);
    float gy = ((l02 + (2.0 * l12)) + l22) - ((l00 + (2.0 * l10)) + l20);
    float mag = sqrt((gx * gx) + (gy * gy));
    return smoothstep(gcu.crt_vector_edge_threshold, (gcu.crt_vector_edge_threshold * 2.0) + 0.02999999932944774627685546875, mag);
}

static inline __attribute__((always_inline))
float vecDwell(thread const float2& uv, thread const float2& res, thread const float& centerMask, constant GhostCrtUniforms& gcu, texture2d<float> contentTexture, sampler contentTextureSmplr)
{
    if (centerMask < 0.25)
    {
        return 0.0;
    }
    float2 px = float2(1.0) / res;
    float lit = 0.0;
    for (int i = 0; i < 8; i++)
    {
        float a = float(i) * 0.785398185253143310546875;
        float2 s = uv + ((float2(cos(a), sin(a)) * 1.7999999523162841796875) * px);
        float2 param = s;
        lit += step(gcu.crt_vector_edge_threshold, vecLuma(param, contentTexture, contentTextureSmplr));
    }
    return centerMask * smoothstep(3.5, 1.0, lit);
}

static inline __attribute__((always_inline))
float decayPiecewise(thread const float& s, thread const float& dt, thread float& tauHi, thread const float& knee, thread float& tauLo, constant GhostCrtUniforms& gcu)
{
    if (s <= 0.0)
    {
        return 0.0;
    }
    float persist = gcu.crt_persistence;
    if (persist <= 0.0)
    {
        return 0.0;
    }
    tauHi *= persist;
    tauLo *= persist;
    if (s > knee)
    {
        float tKnee = tauHi * log(s / knee);
        if (dt <= tKnee)
        {
            return s * exp((-dt) / tauHi);
        }
        return knee * exp((-(dt - tKnee)) / tauLo);
    }
    return s * exp((-dt) / tauLo);
}

static inline __attribute__((always_inline))
float3 decayPiecewise3(thread const float3& s, thread const float& dt, constant GhostCrtUniforms& gcu)
{
    float param = s.x;
    float param_1 = dt;
    float param_2 = 0.001000000047497451305389404296875;
    float param_3 = 0.100000001490116119384765625;
    float param_4 = float3(0.0030000000260770320892333984375, 0.04500000178813934326171875 * (0.5 + gcu.crt_trail_tint), 0.01200000010430812835693359375).x;
    float _306 = decayPiecewise(param, param_1, param_2, param_3, param_4, gcu);
    float param_5 = s.y;
    float param_6 = dt;
    float param_7 = 0.00039999998989515006542205810546875;
    float param_8 = 0.100000001490116119384765625;
    float param_9 = float3(0.0030000000260770320892333984375, 0.04500000178813934326171875 * (0.5 + gcu.crt_trail_tint), 0.01200000010430812835693359375).y;
    float _322 = decayPiecewise(param_5, param_6, param_7, param_8, param_9, gcu);
    float param_10 = s.z;
    float param_11 = dt;
    float param_12 = 0.0003000000142492353916168212890625;
    float param_13 = 0.07999999821186065673828125;
    float param_14 = float3(0.0030000000260770320892333984375, 0.04500000178813934326171875 * (0.5 + gcu.crt_trail_tint), 0.01200000010430812835693359375).z;
    float _339 = decayPiecewise(param_10, param_11, param_12, param_13, param_14, gcu);
    return float3(_306, _322, _339);
}

static inline __attribute__((always_inline))
float doseQuanta(thread const float& inc, thread const float& r)
{
    float p = inc / 0.0005000000237487256526947021484375;
    return 0.0005000000237487256526947021484375 * (floor(p) + step(r, fract(p)));
}

static inline __attribute__((always_inline))
void mainImage(thread float4& fragColor, thread const float2& fragCoord, constant GhostCrtUniforms& gcu, texture2d<float> contentTexture, sampler contentTextureSmplr, texture2d<float> historyTexture, sampler historyTextureSmplr)
{
    float2 res = gcu.iResolution.xy;
    float2 uv = fragCoord / res;
    float dt = lightDelta(gcu);
    float clockDt = clockDelta(gcu);
    float2 param = float2(0.5) / res;
    float4 histP0 = _CRT_SAMPLE(historyTexture, historyTextureSmplr, param);
    float2 param_1 = float2(1.5, 0.5) / res;
    float4 histP1 = _CRT_SAMPLE(historyTexture, historyTextureSmplr, param_1);
    bool initialized = histP1.w > 0.5;
    float param_2 = histP0.x;
    float param_3 = clockDt;
    float seqClock = advanceClock(param_2, param_3, gcu);
    float storedPowerNonce = histP0.y;
    float storedDegaussNonce = histP0.z;
    float powerState = histP0.w;
    float warmClock = histP1.x;
    float aplIIR = histP1.y;
    float param_4 = histP1.z;
    float param_5 = clockDt;
    float degaussClock = advanceClock(param_4, param_5, gcu);
    bool powerOn = int(gcu.crt_power_on) != 0;
    float2 param_6 = float2(8.5, 0.5) / res;
    float4 histP8 = _CRT_SAMPLE(historyTexture, historyTextureSmplr, param_6);
    float3 _992;
    if (initialized)
    {
        _992 = histP8.xyz;
    }
    else
    {
        _992 = float3(0.0);
    }
    float3 gun = _992;
    float _1002;
    if (initialized)
    {
        _1002 = histP8.w;
    }
    else
    {
        _1002 = 0.0;
    }
    float banked = _1002;
    float coilCool = 1.0;
    if (!initialized)
    {
        seqClock = 0.0;
        warmClock = 0.0;
        degaussClock = 1000.0;
        storedPowerNonce = float(int(gcu.crt_power_nonce));
        storedDegaussNonce = float(int(gcu.crt_degauss_nonce));
        powerState = float(powerOn);
    }
    else
    {
        if (storedPowerNonce != float(int(gcu.crt_power_nonce)))
        {
            bool wasOn = powerState > 0.5;
            if (wasOn && (!powerOn))
            {
                float param_7 = 0.0;
                float param_8 = storedPowerNonce;
                PowerOn full = powerOnAt(param_7, param_8, gcu);
                banked = fast::min(banked + seqClock, full.tLight + full.tRise);
            }
            else
            {
                if ((!wasOn) && powerOn)
                {
                    banked *= exp((-seqClock) / fast::max(25.0 * gcu.crt_warmup_time_scale, 0.001000000047497451305389404296875));
                    gun = float3(0.0);
                }
                else
                {
                    banked = 0.0;
                    gun = float3(0.0);
                }
            }
            seqClock = 0.0;
            storedPowerNonce = float(int(gcu.crt_power_nonce));
            powerState = float(powerOn);
        }
        if (storedDegaussNonce != float(int(gcu.crt_degauss_nonce)))
        {
            degaussClock = 0.0;
            storedDegaussNonce = float(int(gcu.crt_degauss_nonce));
        }
    }
    float _1097;
    if (powerOn)
    {
        _1097 = clockDt;
    }
    else
    {
        _1097 = (-3.0) * clockDt;
    }
    float param_9 = warmClock;
    float param_10 = _1097;
    warmClock = advanceClock(param_9, param_10, gcu);
    float aplNow = measureVectorDensity(gcu, contentTexture, contentTextureSmplr);
    float _1113;
    if (initialized)
    {
        _1113 = mix(aplNow, aplIIR, exp((-dt) / 0.119999997317790985107421875));
    }
    else
    {
        _1113 = aplNow;
    }
    aplIIR = _1113;
    float rollPhase = 0.0;
    float rollPrev = 0.0;
    float estHz = 60.0;
    float fieldParity = 0.0;
    if (fragCoord.y < 1.0)
    {
        float x = floor(fragCoord.x);
        if (x < 1.0)
        {
            fragColor = float4(seqClock, storedPowerNonce, storedDegaussNonce, powerState);
        }
        else
        {
            if (x < 2.0)
            {
                fragColor = float4(warmClock, aplIIR, degaussClock, 1.0);
            }
            else
            {
                if ((x < 3.0) && (x >= 2.0))
                {
                    fragColor = float4(float(int(gcu.crt_erase_nonce)), 0.0, 0.0, 0.0);
                }
                else
                {
                    if ((x >= 6.0) && (x < 9.0))
                    {
                        float t = seqClock + banked;
                        float2 param_11 = float2(6.5, 0.5) / res;
                        float4 p6 = _CRT_SAMPLE(historyTexture, historyTextureSmplr, param_11);
                        float4 p7 = float4(0.0);
                        float4 p8 = float4(gun, banked);
                        if (powerOn)
                        {
                            float param_12 = t;
                            float param_13 = storedPowerNonce;
                            PowerOn on = powerOnAt(param_12, param_13, gcu);
                            float light = dot(on.gun, float3(0.2989999949932098388671875, 0.58700001239776611328125, 0.114000000059604644775390625));
                            float kept = 1.0 - fast::clamp(banked / fast::max(on.tLight + on.tRise, 0.001000000047497451305389404296875), 0.0, 1.0);
                            p6 = float4(on.h, on.v, light, on.focus);
                            float param_14 = seqClock;
                            float param_15 = kept;
                            p7 = float4(on.roll, on.skew, autoDegauss(param_14, param_15, gcu), t - on.tLight);
                            p8.x = on.gun.x;
                            p8.y = on.gun.y;
                            p8.z = on.gun.z;
                        }
                        else
                        {
                            p6.z = dot(gun, float3(0.2989999949932098388671875, 0.58700001239776611328125, 0.114000000059604644775390625)) * exp((-seqClock) / 0.0500000007450580596923828125);
                            p7.w = 1.0;
                            if (!initialized)
                            {
                                p6 = float4(1.0, 1.0, 0.0, 1.0);
                            }
                        }
                        float4 _1274;
                        if (x < 7.0)
                        {
                            _1274 = p6;
                        }
                        else
                        {
                            _1274 = (x < 8.0) ? p7 : p8;
                        }
                        fragColor = _1274;
                    }
                    else
                    {
                        fragColor = float4(0.0);
                    }
                }
            }
        }
        return;
    }
    float2 src = uv;
    float xyBeam = 1.0;
    float xyEmber = 0.0;
    if (!powerOn)
    {
        float param_16 = seqClock;
        float param_17 = storedPowerNonce;
        PowerOff _1301 = powerOffAt(param_16, param_17, gcu);
        PowerOff xyOff = _1301;
        src = ((uv - float2(0.5)) / fast::max(xyOff.span, float2(0.00999999977648258209228515625))) + float2(0.5);
        xyBeam = (xyOff.beam * step(abs(src.x - 0.5), 0.5)) * step(abs(src.y - 0.5), 0.5);
        float2 ep = (((fragCoord / res) * 2.0) - float2(1.0)) * float2(res.x / res.y, 1.0);
        xyEmber = xyOff.ember * exp(((-0.5) * dot(ep, ep)) / 0.00014400000509340316057205200195312);
    }
    float2 param_18 = src;
    float3 content = fetchContent(param_18, contentTexture, contentTextureSmplr);
    float3 param_19 = content;
    float3 drive = signalToDrive(param_19, gcu);
    float ablComp = 1.0 / (1.0 + ((gcu.crt_abl * fast::max(aplIIR - 0.3499999940395355224609375, 0.0)) * 2.2000000476837158203125));
    drive *= ablComp;
    drive *= (gun * (powerOn ? 1.0 : xyBeam));
    float2 param_20 = src;
    float2 param_21 = res;
    float vMask = vecBeamMask(param_20, param_21, gcu, contentTexture, contentTextureSmplr);
    float2 param_22 = src;
    float2 param_23 = res;
    float param_24 = vMask;
    float vDwell = (vecDwell(param_22, param_23, param_24, gcu, contentTexture, contentTextureSmplr) * dot(gun, float3(0.2989999949932098388671875, 0.58700001239776611328125, 0.114000000059604644775390625))) * xyBeam;
    drive = (drive * vMask) + (gun * xyEmber);
    if ((gcu.crt_vector_grain > 0.0) && (vMask > 0.00999999977648258209228515625))
    {
        float2 param_25 = fragCoord + float2(fract(gcu.iTime * 41.0) * 613.0, 7.0);
        float g = hash12(param_25);
        drive *= (1.0 + (gcu.crt_vector_grain * (g - 0.5)));
    }
    if ((gcu.crt_cursor_overdrive > 0.0) && false)
    {
        float age = gcu.iTime - gcu.iTime;
        if ((age >= 0.0) && (age < 0.25))
        {
            float2 cpos = float2(-1000000.0);
            float2 csz = float2(0.0);
            bool _1469 = fragCoord.x >= cpos.x;
            bool _1480;
            if (_1469)
            {
                _1480 = fragCoord.x <= (cpos.x + csz.x);
            }
            else
            {
                _1480 = _1469;
            }
            bool inX = _1480;
            bool _1486 = fragCoord.y <= cpos.y;
            bool _1497;
            if (_1486)
            {
                _1497 = fragCoord.y >= (cpos.y - csz.y);
            }
            else
            {
                _1497 = _1486;
            }
            bool inY = _1497;
            if (inX && inY)
            {
                drive *= (1.0 + (gcu.crt_cursor_overdrive * exp((-age) / 0.039999999105930328369140625)));
            }
        }
    }
    float2 param_26 = uv;
    float4 hist = _CRT_SAMPLE(historyTexture, historyTextureSmplr, param_26);
    float3 param_27 = hist.xyz;
    float param_28 = dt;
    float3 excited = decayPiecewise3(param_27, param_28, gcu);
    float2 param_29 = float2(2.5, 0.5) / res;
    float4 histP2n = _CRT_SAMPLE(historyTexture, historyTextureSmplr, param_29);
    bool _1541;
    if (initialized)
    {
        _1541 = histP2n.x != float(int(gcu.crt_erase_nonce));
    }
    else
    {
        _1541 = initialized;
    }
    if (_1541)
    {
        excited = float3(0.0);
        hist.x = 0.0;
        hist.y = 0.0;
        hist.z = 0.0;
    }
    float3 newState = fast::max(drive, excited);
    float dose = hist.w;
    float emitLum = dot(newState, float3(0.2989999949932098388671875, 0.58700001239776611328125, 0.114000000059604644775390625));
    float inc = ((emitLum * clockDt) * 9.6999996458180248737335205078125e-05) * gcu.crt_burnin_rate;
    if (inc > 0.0)
    {
        float2 param_30 = fragCoord + float2(fract(gcu.iTime) * 917.0, 0.0);
        float r = hash12(param_30);
        float param_31 = inc;
        float param_32 = r;
        dose += doseQuanta(param_31, param_32);
        dose = fast::min(dose, 1.0);
    }
    fragColor = float4(newState, dose);
}

fragment monoscope_phosphor_state_out monoscope_phosphor_state(constant GhostCrtUniforms& gcu [[buffer(0)]], texture2d<float> contentTexture [[texture(0)]], texture2d<float> historyTexture [[texture(1)]], sampler contentTextureSmplr [[sampler(0)]], sampler historyTextureSmplr [[sampler(1)]], float4 gl_FragCoord [[position]])
{
    monoscope_phosphor_state_out out = {};
    float2 _crtFragCoord = float2(gl_FragCoord.x, gcu.iResolution.y - gl_FragCoord.y);
    float2 param_1 = _crtFragCoord;
    float4 param;
    mainImage(param, param_1, gcu, contentTexture, contentTextureSmplr, historyTexture, historyTextureSmplr);
    out.FragColor = param;
    return out;
}
