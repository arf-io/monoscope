#pragma clang diagnostic ignored "-Wmissing-prototypes"

#include <metal_stdlib>
#include <simd/simd.h>

using namespace metal;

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
    float _401;
    if (gcu.crt_tube_age >= 0.0)
    {
        _401 = fast::clamp(gcu.crt_tube_age, 0.0, 1.0);
    }
    else
    {
        _401 = 1.0 - smoothstep(1.5, 2.599999904632568359375, gcu.crt_curve_radius);
    }
    return _401;
}

static inline __attribute__((always_inline))
float tubeWear()
{
    return 0.0;
}

static inline __attribute__((always_inline))
float hash12(thread const float2& p)
{
    float3 p3 = fract(p.xyx * 0.103100001811981201171875);
    p3 += float3(dot(p3, p3.yzx + float3(33.3300018310546875)));
    return fract((p3.x + p3.y) * p3.z);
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
    s.tLight = (16.0 * ws) * jit;
    s.tRise = 10.0 * ws;
    if (gcu.crt_power_light > 0.0)
    {
        s.tLight = (gcu.crt_power_light * ws) * jit;
    }
    if (gcu.crt_power_rise > 0.0)
    {
        s.tRise = gcu.crt_power_rise * ws;
    }
    float k = (t - s.tLight) / fast::max(s.tRise, 0.001000000047497451305389404296875);
    s.gun = float3(smoothstep(0.0, 1.0, k));
    k = fast::clamp(k, 0.0, 1.0);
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
float measureAPL(texture2d<float> contentTexture, sampler contentTextureSmplr)
{
    float apl = 0.0;
    for (int y = 0; y < 4; y++)
    {
        for (int x = 0; x < 4; x++)
        {
            float2 uv = (float2(float(x), float(y)) + float2(0.5)) / float2(4.0);
            float2 param = uv;
            apl += dot(fetchContent(param, contentTexture, contentTextureSmplr), float3(0.2989999949932098388671875, 0.58700001239776611328125, 0.114000000059604644775390625));
        }
    }
    return apl / 16.0;
}

static inline __attribute__((always_inline))
float autoDegauss(thread const float& seq, thread const float& kept)
{
    return 0.0;
}

static inline __attribute__((always_inline))
float3 adjustChroma(thread const float3& c)
{
    return c;
}

static inline __attribute__((always_inline))
float3 signalToDrive(thread const float3& linearContent, constant GhostCrtUniforms& gcu)
{
    float3 signal = powr(fast::max(linearContent, float3(0.0)), float3(0.4545454680919647216796875));
    float3 param = signal;
    signal = (adjustChroma(param) * gcu.crt_contrast) + float3(gcu.crt_brightness);
    signal = fast::clamp(signal, float3(0.0), float3(1.39999997615814208984375));
    return powr(signal, float3(gcu.crt_tube_gamma));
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
    float3 _574;
    if (initialized)
    {
        _574 = histP8.xyz;
    }
    else
    {
        _574 = float3(0.0);
    }
    float3 gun = _574;
    float _584;
    if (initialized)
    {
        _584 = histP8.w;
    }
    else
    {
        _584 = 0.0;
    }
    float banked = _584;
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
    float _679;
    if (powerOn)
    {
        _679 = clockDt;
    }
    else
    {
        _679 = (-3.0) * clockDt;
    }
    float param_9 = warmClock;
    float param_10 = _679;
    warmClock = advanceClock(param_9, param_10, gcu);
    float aplNow = measureAPL(contentTexture, contentTextureSmplr);
    float _695;
    if (initialized)
    {
        _695 = mix(aplNow, aplIIR, exp((-dt) / 0.119999997317790985107421875));
    }
    else
    {
        _695 = aplNow;
    }
    aplIIR = _695;
    float2 param_11 = float2(2.5, 0.5) / res;
    float4 histP2 = _CRT_SAMPLE(historyTexture, historyTextureSmplr, param_11);
    float param_12 = histP2.x;
    float param_13 = clockDt;
    float eraseClock = advanceClock(param_12, param_13, gcu);
    float storedEraseNonce = histP2.y;
    float mismatchIIR = histP2.z;
    if (!initialized)
    {
        eraseClock = 1000.0;
        storedEraseNonce = float(int(gcu.crt_erase_nonce));
        mismatchIIR = 0.0;
    }
    else
    {
        if (storedEraseNonce != float(int(gcu.crt_erase_nonce)))
        {
            eraseClock = 0.0;
            storedEraseNonce = float(int(gcu.crt_erase_nonce));
        }
    }
    if ((eraseClock > 1.2000000476837158203125) && (mismatchIIR > 0.3499999940395355224609375))
    {
        eraseClock = 0.0;
    }
    bool dvstFlooded = false;
    if (powerOn)
    {
        float param_14 = 0.0;
        float param_15 = storedPowerNonce;
        PowerOn warmUp = powerOnAt(param_14, param_15, gcu);
        dvstFlooded = (seqClock + banked) < ((warmUp.tLight + warmUp.tRise) + (4.0 * gcu.crt_warmup_time_scale));
        if (dvstFlooded)
        {
            eraseClock = 0.0;
        }
    }
    float2 param_16 = float2(5.5, 0.5) / res;
    float4 histP5 = _CRT_SAMPLE(historyTexture, historyTextureSmplr, param_16);
    float writeClock = histP5.x;
    float inkCoverage = histP2.w;
    bool _810;
    if (initialized)
    {
        _810 = histP0.y != float(int(gcu.crt_power_nonce));
    }
    else
    {
        _810 = initialized;
    }
    bool dvstPowerEvent = _810;
    if ((!initialized) || dvstPowerEvent)
    {
        writeClock = 0.0;
    }
    else
    {
        if (eraseClock < 0.75)
        {
            writeClock = 0.0;
        }
        else
        {
            float param_17 = writeClock;
            float param_18 = clockDt;
            writeClock = advanceClock(param_17, param_18, gcu);
        }
    }
    float dvstFullness = fast::clamp(inkCoverage / 0.0900000035762786865234375, 0.0, 1.0);
    float dvstDrawT = (0.180000007152557373046875 + (2.2999999523162841796875 * dvstFullness)) / fast::max(gcu.crt_dvst_write_rate, 0.00999999977648258209228515625);
    float dvstOrdMax = 1.059999942779541015625;
    float dvstFront = (writeClock / fast::max(dvstDrawT, 0.001000000047497451305389404296875)) * dvstOrdMax;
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
                if (x < 3.0)
                {
                    float storedCnt = 0.0;
                    float deadCnt = 0.0;
                    float inkCnt = 0.0;
                    for (int i = 0; i < 256; i++)
                    {
                        float2 guv = fract((float2(0.75487768650054931640625, 0.56984031200408935546875) * float(i)) + float2(0.5));
                        guv.y = fast::max(guv.y, 2.5 / res.y);
                        float2 param_19 = guv;
                        float raw = dot(fetchContent(param_19, contentTexture, contentTextureSmplr), float3(0.2989999949932098388671875, 0.58700001239776611328125, 0.114000000059604644775390625));
                        if (raw >= 0.07999999821186065673828125)
                        {
                            inkCnt += 1.0;
                        }
                        float2 param_20 = guv;
                        float st = _CRT_SAMPLE(historyTexture, historyTextureSmplr, param_20).x;
                        if (st > 0.5)
                        {
                            storedCnt += 1.0;
                            if (raw < 0.07999999821186065673828125)
                            {
                                deadCnt += 1.0;
                            }
                        }
                    }
                    float _958;
                    if (storedCnt > 3.5)
                    {
                        _958 = deadCnt / storedCnt;
                    }
                    else
                    {
                        _958 = 0.0;
                    }
                    float mismatch = _958;
                    float _968;
                    if (initialized)
                    {
                        _968 = mix(mismatch, mismatchIIR, exp((-dt) / 0.07999999821186065673828125));
                    }
                    else
                    {
                        _968 = 0.0;
                    }
                    float mm = _968;
                    float inkCov = inkCnt / 256.0;
                    fragColor = float4(eraseClock, storedEraseNonce, mm, inkCov);
                }
                else
                {
                    if (x < 6.0)
                    {
                        fragColor = float4(writeClock, 0.0, 0.0, 0.0);
                    }
                    else
                    {
                        if ((x >= 6.0) && (x < 9.0))
                        {
                            float t = seqClock + banked;
                            float2 param_21 = float2(6.5, 0.5) / res;
                            float4 p6 = _CRT_SAMPLE(historyTexture, historyTextureSmplr, param_21);
                            float4 p7 = float4(0.0);
                            float4 p8 = float4(gun, banked);
                            if (powerOn)
                            {
                                float param_22 = t;
                                float param_23 = storedPowerNonce;
                                PowerOn on = powerOnAt(param_22, param_23, gcu);
                                float light = dot(on.gun, float3(0.2989999949932098388671875, 0.58700001239776611328125, 0.114000000059604644775390625));
                                float kept = 1.0 - fast::clamp(banked / fast::max(on.tLight + on.tRise, 0.001000000047497451305389404296875), 0.0, 1.0);
                                p6 = float4(on.h, on.v, light, on.focus);
                                float param_24 = seqClock;
                                float param_25 = kept;
                                p7 = float4(on.roll, on.skew, autoDegauss(param_24, param_25), t - on.tLight);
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
                            float4 _1099;
                            if (x < 7.0)
                            {
                                _1099 = p6;
                            }
                            else
                            {
                                _1099 = (x < 8.0) ? p7 : p8;
                            }
                            fragColor = _1099;
                        }
                        else
                        {
                            fragColor = float4(0.0);
                        }
                    }
                }
            }
        }
        return;
    }
    float2 src = uv;
    float2 param_26 = src;
    float3 content = fetchContent(param_26, contentTexture, contentTextureSmplr);
    float3 param_27 = content;
    float3 drive = signalToDrive(param_27, gcu);
    float ablComp = 1.0 / (1.0 + ((gcu.crt_abl * fast::max(aplIIR - 0.3499999940395355224609375, 0.0)) * 2.2000000476837158203125));
    drive *= ablComp;
    drive *= float(powerOn);
    float mdrive = dot(drive, float3(0.2989999949932098388671875, 0.58700001239776611328125, 0.114000000059604644775390625));
    drive = float3(mdrive, 0.0, 0.0);
    float2 param_28 = uv;
    float4 histD = _CRT_SAMPLE(historyTexture, historyTextureSmplr, param_28);
    float stored = histD.x;
    float flash = histD.y * exp((-dt) / 0.180000007152557373046875);
    float wthru = 0.0;
    float drvL = drive.x;
    bool inCursor = false;
    if (false)
    {
        float2 cpos = float2(-1000000.0);
        float2 csz = float2(0.0);
        bool _1179 = fragCoord.x >= (cpos.x - 1.0);
        bool _1191;
        if (_1179)
        {
            _1191 = fragCoord.x <= ((cpos.x + csz.x) + 1.0);
        }
        else
        {
            _1191 = _1179;
        }
        bool _1200;
        if (_1191)
        {
            _1200 = fragCoord.y <= (cpos.y + 1.0);
        }
        else
        {
            _1200 = _1191;
        }
        bool _1212;
        if (_1200)
        {
            _1212 = fragCoord.y >= ((cpos.y - csz.y) - 1.0);
        }
        else
        {
            _1212 = _1200;
        }
        inCursor = _1212;
    }
    if (!powerOn)
    {
        stored *= exp((-dt) / 0.0500000007450580596923828125);
        flash *= exp((-dt) / 0.0199999995529651641845703125);
    }
    else
    {
        if (dvstFlooded)
        {
            stored = 1.0;
            flash = 0.0;
        }
        else
        {
            if (eraseClock < 0.01200000010430812835693359375)
            {
                stored = 1.10000002384185791015625;
                flash = 0.0;
            }
            else
            {
                if (eraseClock < 0.20000000298023223876953125)
                {
                    stored *= exp((-dt) / 0.04500000178813934326171875);
                    flash = 0.0;
                }
                else
                {
                    if (eraseClock < 0.75)
                    {
                        stored = 0.0;
                        flash = 0.0;
                    }
                    else
                    {
                        float dvstOrd = (1.0 - uv.y) + (uv.x * 0.0599999986588954925537109375);
                        bool reached = dvstFront >= dvstOrd;
                        if ((((!inCursor) && (drvL >= 0.3499999940395355224609375)) && (stored < 0.5)) && reached)
                        {
                            stored = 1.0;
                            flash = 1.0;
                        }
                    }
                }
            }
        }
    }
    if (inCursor && (drvL > 0.1500000059604644775390625))
    {
        wthru = 0.64999997615814208984375;
    }
    float doseD = histD.w;
    float incD = ((((stored * 0.5) + (flash * 0.5)) * clockDt) * 9.6999996458180248737335205078125e-05) * gcu.crt_burnin_rate;
    if (incD > 0.0)
    {
        float2 param_29 = fragCoord + float2(fract(gcu.iTime) * 917.0, 0.0);
        float rD = hash12(param_29);
        float param_30 = incD;
        float param_31 = rD;
        doseD += doseQuanta(param_30, param_31);
        doseD = fast::min(doseD, 1.0);
    }
    fragColor = float4(stored, flash, wthru, doseD);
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
