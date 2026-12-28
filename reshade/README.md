# monoscope ReShade / gamescope pack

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
GLSL passes that the other packs are made from. Of the 93 parameters it
draws 30. The others have no effect here, also where a preset sets them.

Drawn: `brightness`, `contrast`, `focus`, `geom_mode`, `curve_radius`, `corner_radius`, `bezel`, `scan_lines`, `scan_min_width`, `scan_bloom`, `h_bandwidth`, `mask_type`, `mask_strength`, `phosphor`, `persistence`, `trail_tint`, `era`, `warmup_time_scale`, `halation`, `diffusion`, `glass_tint`, `noise`, `vector_trace`, `radar_overlay`, `radar_sweep`, `radar_sweep_rate`, `power_light`, `power_rise`, `tube_age`, `power_start`.

A set comes on as the preset says (`power_start`): cold, it warms up when the
effect is loaded, and again when the host loads it anew, as vkBasalt does when
a window changes its size; warm, the picture is there at once. In ReShade it is
"Start", in a vkBasalt config `Ghost_PowerStart` (0 cold, 1 warm). Switching
off is not drawn.

Not drawn:

- video: `g2_screen`, `tint`, `saturation`, `color_temp`, `tube_gamma`
- geometry: `curve_look`, `h_size`, `v_size`, `h_pos`, `v_pos`, `pincushion`, `trapezoid`, `parallelogram`, `rotation`, `overscan`
- scan: `interlace`, `misconvergence`, `smooth_scroll`, `smooth_cell_px`, `rolling_scan`, `rolling_gain`, `scan_rate`
- mask: `mask_triads`, `mask_fade`, `damper_wires`
- phosphor: `color_mix`, `cursor_overdrive`, `dvst_auto_erase`, `dvst_hold_dim`, `dvst_orange_refresh`, `dvst_write_rate`, `pdp_dither`, `pdp_contour`, `pdp_black_floor`
- artifacts: `v_hold`, `h_hold`, `hum_amp`, `hum_period`, `emi_wobble`, `hv_breathing`, `abl`, `retrace_lines`, `flicker`, `post_test`
- burnin: `burnin_rate`, `burnin_visibility`, `burnin_vintage`
- vector: `vector_mode`, `vector_beam_core`, `vector_beam_halo`, `vector_halo_detail`, `vector_dot_gain`, `vector_edge_threshold`, `vector_flicker`, `vector_grain`
- system: `power_on`, `power_nonce`, `degauss_nonce`, `debug_state`, `erase_nonce`
- power: `power_off`, `power_glow`, `auto_degauss`
