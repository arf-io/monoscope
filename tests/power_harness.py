#!/usr/bin/env python3
"""Render power sequences in headless Chrome with a fixed time step.

The page runs the two shader templates in WebGL2, exactly as the WebGL2
exporter assembles them, steps a fixed dt, flips the power switch at the
requested times, and reports what reached the screen. No wall clock is
involved, so a run is repeatable.

    render(crt_dir, preset, seconds, captures, events, ...) -> list of frames

Each frame is a dict: t, mean, max, rows (mean luma per row, top first),
cols (mean luma per column), rgb (mean per channel), px (a few named
samples) and, with png=True, a data URL of the frame.

Needs Google Chrome or Chromium. Set CHROME to name the binary.
"""
import importlib.util
import json
import os
import re
import shutil
import subprocess
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
CRT = os.path.dirname(HERE)

CHROME_CANDIDATES = (
    "google-chrome", "google-chrome-stable", "chromium", "chromium-browser",
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
    "/Applications/Chromium.app/Contents/MacOS/Chromium",
)

PAGE = r"""<!doctype html><meta charset="utf-8"><canvas id="c"></canvas>
<pre id="out"></pre><script>
@@EXPORTER@@
const JOB = @@JOB@@;
const W = JOB.w, H = JOB.h, out = [];
function fail(m) { document.getElementById('out').textContent =
  JSON.stringify({error: String(m)}); }
function scene(g) {
  const k = JOB.content;
  g.fillStyle = '#000'; g.fillRect(0, 0, W, H);
  if (k === 'white') { g.fillStyle = '#fff'; g.fillRect(0, 0, W, H); return; }
  if (k === 'tv') {
    const sky = g.createLinearGradient(0, 0, 0, H * 0.6);
    sky.addColorStop(0, '#4a78b8'); sky.addColorStop(1, '#c8d4dc');
    g.fillStyle = sky; g.fillRect(0, 0, W, H);
    g.fillStyle = '#3f6b32'; g.fillRect(0, H * 0.6, W, H * 0.4);
    g.fillStyle = '#7d4a2c'; g.fillRect(W * 0.12, H * 0.36, W * 0.26, H * 0.34);
    g.fillStyle = '#b03a2e'; g.beginPath(); g.moveTo(W * 0.08, H * 0.37);
    g.lineTo(W * 0.25, H * 0.2); g.lineTo(W * 0.42, H * 0.37); g.fill();
    g.fillStyle = '#f2dcc0'; g.beginPath();
    g.arc(W * 0.66, H * 0.42, H * 0.15, 0, 7); g.fill();
    g.fillStyle = '#2b2f55'; g.fillRect(W * 0.55, H * 0.57, W * 0.22, H * 0.43);
    g.fillStyle = '#ffe9a0'; g.beginPath();
    g.arc(W * 0.88, H * 0.14, H * 0.06, 0, 7); g.fill();
    return;
  }
  if (k === 'vector') {
    g.strokeStyle = '#fff'; g.lineWidth = 1.6;
    const poly = (x, y, r, n, j) => { g.beginPath();
      for (let i = 0; i <= n; i++) { const a = i / n * 6.2832;
        const q = r * (1 + j * Math.sin(a * 5 + x)); 
        g.lineTo(x + q * Math.cos(a), y + q * Math.sin(a)); } g.stroke(); };
    poly(W * 0.22, H * 0.3, H * 0.12, 11, 0.25);
    poly(W * 0.78, H * 0.66, H * 0.15, 12, 0.22);
    g.strokeStyle = '#f66'; poly(W * 0.7, H * 0.22, H * 0.06, 9, 0.3);
    g.strokeStyle = '#6cf'; g.beginPath(); g.moveTo(W * 0.5, H * 0.42);
    g.lineTo(W * 0.53, H * 0.56); g.lineTo(W * 0.47, H * 0.56); g.closePath();
    g.stroke(); g.strokeStyle = '#fd5'; g.strokeRect(W * 0.1, H * 0.78, W * 0.16, H * 0.1);
    return;
  }
  const fs = Math.round(H / 20); g.fillStyle = '#e8e8e8';
  g.font = fs + 'px Menlo, DejaVu Sans Mono, monospace'; g.textBaseline = 'top';
  const L = ['$ ls -l /usr/share/tubes', 'total 62', '-rw-r--r-- 1 root  4096 p22.tbl',
    '-rw-r--r-- 1 root  4096 p31.tbl', '-rw-r--r-- 1 root  8192 p39.tbl',
    '-rw-r--r-- 1 root  2048 p4.tbl', '$ make warmup', 'heater   6.3 V  ok',
    'focus    4.2 kV ok', 'anode   22.0 kV ok', 'READY.', '$ _'];
  L.forEach((s, i) => g.fillText(s, W * 0.05, H * 0.07 + i * fs * 1.45));
}
try {
  const cv = document.getElementById('c'); cv.width = W; cv.height = H;
  const gl = cv.getContext('webgl2', {alpha: false, antialias: false,
    preserveDrawingBuffer: true});
  if (!gl || !gl.getExtension('EXT_color_buffer_float'))
    throw new Error('WebGL2 with EXT_color_buffer_float is not available');
  const sh = (t, s) => { const o = gl.createShader(t); gl.shaderSource(o, s);
    gl.compileShader(o);
    if (!gl.getShaderParameter(o, gl.COMPILE_STATUS))
      throw new Error(gl.getShaderInfoLog(o)); return o; };
  const VS = '#version 300 es\nvoid main(){vec2 p=vec2(float((gl_VertexID<<1)&2),'
    + 'float(gl_VertexID&2));gl_Position=vec4(p*2.0-1.0,0.0,1.0);}';
  const prog = (body) => { const p = gl.createProgram();
    gl.attachShader(p, sh(gl.VERTEX_SHADER, VS));
    gl.attachShader(p, sh(gl.FRAGMENT_SHADER, body)); gl.linkProgram(p);
    if (!gl.getProgramParameter(p, gl.LINK_STATUS))
      throw new Error(gl.getProgramInfoLog(p));
    const u = {}; for (const n of ['iResolution', 'iTime', 'iTimeDelta', 'iFrame',
      'iChannel0', 'iChannel1']) u[n] = gl.getUniformLocation(p, n);
    return {p, u}; };
  let power = true, nonce = 1, erase = 0, degauss = 0, A, B;
  const build = () => { const d = PRELUDE + JOB.defines
      + '#define CRT_POWER_ON ' + (power ? 1 : 0)
      + '\n#define CRT_POWER_NONCE ' + nonce
      + '\n#define CRT_DEGAUSS_NONCE ' + degauss
      + '\n#define CRT_ERASE_NONCE ' + erase + '\n';
    A = prog(d + JOB.state + MAIN_STATE);
    B = prog(d + JOB.display + MAIN_DISPLAY); };
  const tex = (f, t, i, src) => { const o = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, o);
    for (const [k, v] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR],
      [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE],
      [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, k, v);
    if (src) gl.texImage2D(gl.TEXTURE_2D, 0, f, gl.RGBA, t, src);
    else gl.texImage2D(gl.TEXTURE_2D, 0, f, W, H, 0, gl.RGBA, t, null);
    return o; };
  const doc = document.createElement('canvas'); doc.width = W; doc.height = H;
  const g2 = doc.getContext('2d'); g2.setTransform(1, 0, 0, -1, 0, H); 
  const raw = document.createElement('canvas'); raw.width = W; raw.height = H;
  scene(raw.getContext('2d')); g2.drawImage(raw, 0, 0);
  const content = tex(gl.SRGB8_ALPHA8, gl.UNSIGNED_BYTE, 0, doc);
  const st = [0, 1].map(() => tex(gl.RGBA16F, gl.HALF_FLOAT, 0, null));
  const fb = st.map(t => { const f = gl.createFramebuffer();
    gl.bindFramebuffer(gl.FRAMEBUFFER, f);
    gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, t, 0);
    return f; });
  let cur = 0, time = 0, frame = 0;
  const pass = (pr, f, t0, t1, dt) => { gl.bindFramebuffer(gl.FRAMEBUFFER, f);
    gl.viewport(0, 0, W, H); gl.useProgram(pr.p);
    gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, t0);
    gl.activeTexture(gl.TEXTURE1); gl.bindTexture(gl.TEXTURE_2D, t1);
    gl.uniform3f(pr.u.iResolution, W, H, 1); gl.uniform1f(pr.u.iTime, time);
    gl.uniform1f(pr.u.iTimeDelta, dt); gl.uniform1i(pr.u.iFrame, frame);
    gl.uniform1i(pr.u.iChannel0, 0); gl.uniform1i(pr.u.iChannel1, 1);
    gl.drawArrays(gl.TRIANGLES, 0, 3); };
  const buf = new Uint8Array(W * H * 4);
  const grab = (t) => { gl.readPixels(0, 0, W, H, gl.RGBA, gl.UNSIGNED_BYTE, buf);
    const rows = new Array(H).fill(0), cols = new Array(W).fill(0), rgb = [0, 0, 0];
    let max = 0; for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      const i = (y * W + x) * 4, l = 0.299 * buf[i] + 0.587 * buf[i + 1] + 0.114 * buf[i + 2];
      rows[H - 1 - y] += l / W; cols[x] += l / H; if (l > max) max = l;
      for (let c = 0; c < 3; c++) rgb[c] += buf[i + c] / (W * H); }
    const r1 = v => Math.round(v * 100) / 100;
    const o = {t: r1(t), mean: r1(rows.reduce((a, b) => a + b) / H), max: r1(max),
      rows: rows.map(r1), cols: cols.map(r1), rgb: rgb.map(r1)};
    if (JOB.png) o.png = cv.toDataURL('image/png'); out.push(o); };
  build();
  const ev = JOB.events.slice(), caps = JOB.captures.slice();
  const N = Math.round(JOB.seconds / JOB.dt);
  for (let i = 1; i <= N; i++) { const t = i * JOB.dt;
    while (ev.length && ev[0].t <= t + 1e-6) { const e = ev.shift();
      if ('power' in e) { power = e.power; nonce++; }
      if (e.erase) erase++; if (e.degauss) degauss++; build(); }
    time += JOB.dt; pass(A, fb[cur], content, st[1 - cur], JOB.dt);
    const due = caps.length && caps[0] <= t + 1e-6;
    if (due) { pass(B, null, st[cur], st[cur], JOB.dt); grab(t);
      while (caps.length && caps[0] <= t + 1e-6) caps.shift(); }
    cur = 1 - cur; frame++; }
  document.getElementById('out').textContent = JSON.stringify({frames: out});
} catch (e) { fail(e); }
</script>"""


def find_chrome():
    env = os.environ.get("CHROME")
    for cand in ((env,) if env else ()) + CHROME_CANDIDATES:
        path = shutil.which(cand) or (cand if os.path.exists(cand) else None)
        if path:
            return path
    return None


def _webgl(crt_dir):
    spec = importlib.util.spec_from_file_location(
        "transpile_webgl", os.path.join(crt_dir, "tools", "transpile_webgl.py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def _exporter_js(src):
    """The exporter page's own GLSL wrappers (PRELUDE, MAIN_STATE,
    MAIN_DISPLAY), as JavaScript source."""
    a = src.index("const PRELUDE = [")
    return src[a:src.index("function fail(", a)]


def render(crt_dir, preset, seconds, captures, events=(), content="text",
           overrides=None, size=(480, 360), dt=1 / 60, png=False):
    chrome = find_chrome()
    if not chrome:
        raise RuntimeError("no Chrome or Chromium found")
    mod = _webgl(crt_dir)
    mod.WARMUP_CAP = 1.0            # the preset's own warm-up pacing
    params = mod.load_params()
    with open(os.path.join(crt_dir, "presets", preset + ".json")) as f:
        vals = dict(json.load(f)["params"])
    vals.update(overrides or {})
    job = {
        "w": size[0], "h": size[1], "dt": dt, "seconds": seconds,
        "captures": sorted(captures), "events": sorted(events, key=lambda e: e["t"]),
        "content": content, "png": png,
        "defines": mod.define_block(params, vals),
        "state": mod.adapt_body(mod.load_template("state")),
        "display": mod.adapt_body(mod.load_template("display")),
    }
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as td:
        page = os.path.join(td, "job.html")
        with open(page, "w") as f:
            f.write(PAGE.replace("@@EXPORTER@@", _exporter_js(mod.TEMPLATE))
                    .replace("@@JOB@@", mod.js_str_payload(job)))
        r = subprocess.run(
            [chrome, "--headless=new", "--no-sandbox", "--disable-extensions",
             "--no-first-run", "--enable-unsafe-swiftshader",
             "--user-data-dir=" + os.path.join(td, "profile"),
             "--dump-dom", "file://" + page],
            capture_output=True, text=True, timeout=300)
    m = re.search(r'<pre id="out">(.*?)</pre>', r.stdout, re.S)
    if not m or not m.group(1):
        raise RuntimeError("no result from Chrome: " + r.stderr[-800:])
    doc = json.loads(m.group(1).replace("&lt;", "<").replace("&gt;", ">")
                     .replace("&amp;", "&"))
    if "error" in doc:
        raise RuntimeError(doc["error"])
    return doc["frames"]
