# Monoscope in Ghostty

Ghostty can run custom shaders, but a stock build gives each shader only the current frame. Monoscope also needs the previous frame, to keep phosphor glowing after the beam has moved on. These patches add it.

| Patch | Applies to | Adds |
| --- | --- | --- |
| `ghostty-1.3.1.patch` | Ghostty 1.3.1 | The previous frame as `iChannel1`, and mouse clicks that follow a curved tube |
| `ghostty-main.patch` | Ghostty main at `5207048` | The previous frame as `iChannel1` |

The same branches are in [arf-io/ghostty](https://github.com/arf-io/ghostty): `monoscope-v1.3.1` and `custom-shader-feedback`.

## Build Ghostty

```sh
git clone --branch v1.3.1 https://github.com/ghostty-org/ghostty.git
cd ghostty
git am /path/to/monoscope/ghostty/ghostty-1.3.1.patch
```

Then follow Ghostty's own [build instructions](https://ghostty.org/docs/install/build). Version 1.3.1 needs Zig 0.15.2, which cannot build it with the macOS 27 SDK. On macOS 27, use `ghostty-main.patch` and Zig 0.17.0:

```sh
git clone https://github.com/ghostty-org/ghostty.git
cd ghostty
git checkout 5207048aea7d069085138ae3c756ea221d2f99cf
git am /path/to/monoscope/ghostty/ghostty-main.patch
```

## Set up the shaders

Run these from the root of this repository:

```sh
export GHOSTTY_CRT_HOME="$HOME/.config/ghostty"
mkdir -p "$GHOSTTY_CRT_HOME/crt"
cp -R params.json presets templates "$GHOSTTY_CRT_HOME/crt/"
python3 tools/crtctl preset trinitron-pvm
```

Add this to `~/.config/ghostty/config`. The order matters.

```
custom-shader = shaders/phosphor-state.glsl
custom-shader = shaders/crt-display.glsl
custom-shader-animation = always
alpha-blending = linear-corrected
```

Keep the last line on macOS. Ghostty's default there gives shaders gamma-encoded colour, which makes the picture about four times too dark and hides the trails.

`python3 tools/crtctl presets` lists the other tubes. `python3 tools/crtctl` opens the control panel.

## Licence

Ghostty is MIT licensed, and so are these patches.
