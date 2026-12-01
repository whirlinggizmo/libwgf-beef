# libwgf-beef

libwgf's [Beef](https://www.beeflang.org/) binding: [libwgf](https://github.com/whirlinggizmo/libwgf)
from Beef, in a repo of its own (libwgf knows nothing of it). Laid out after libwgf-daslang and
libwgf-zenc.

- **The binding** (`binding/Wgf/`): a Beef library project with libwgf's whole C API under its C
  names (`src/Wgf.bf`), and what a program needs to link it. A program depends on the `Wgf`
  project and writes `using Wgf; using static Wgf.Api;`.
- **The generator** (`tools/gen_binding.py`, with `tools/beefbinding.py`): writes `Wgf.bf` and
  `wgf_inline.c` from `binding/libwgf-api.json`, libwgf's API as the libwgf it's pinned to
  stages it (`share/wgf/libwgf-api.json`); `--wgf <variant>` moves the pin, `--check` says
  whether anything is stale.
- **The test** (`binding/test/`): calls that cross by value both ways, enums, constants and a
  stock color. It prints PASS.
- **Examples** (`examples/asteroids/`): libwgf-daslang's Asteroids in Beef, function for function,
  with libwgf's assets and autopilot playthrough.

## How the types cross

- **Handles** (`wgf_actor_t`, ...), `wgf_handle_t` and `wgf_color_t`: typealiases of `uint32`, 0
  for none.
- **Enums:** Beef enums over `int32`. Each value is also a constant in `Wgf.Api` under its C name,
  so `wgf_keyboard_is_down(WGF_KEY_SPACE)` reads as it does in C.
- **The math values** (`wgf_vec2_t`, `wgf_vec3_t`, `wgf_vec4_t`, `wgf_quat_t`, `wgf_mat4_t`):
  `[CRepr]` structs with the header's fields, passed and returned by value as C does.
- **Strings:** `char8*`; a Beef `String` converts implicitly. A string a call gives is libwgf's:
  copy it to keep it past the next call.
- **Pointers** (arrays, out-parameters): Beef pointers, `&array` for a fixed-size array.
- **Constants:** each enum value and numeric `#define`; the stock colors (`WGF_COLOR_RED`) are
  properties that call `wgf_color_get`.
- **`static inline` calls** (the math): the generator writes `binding/Wgf/wgf_inline.c`, one
  exported wrapper each (`wgfbeef_<name>`), which the `Wgf` project compiles and its externs link
  to. With link-time optimization they inline away again.
- **Callbacks** (`wgf_app_callback_t`): `function void(void* user)`; pass a static method,
  `=> OnFrame`.
- **Not bound:** the variadic `wgf_log_format`, and the logging macros (`wgf_log_info`, ...).

A parameter named like a Beef keyword gets a trailing underscore (`out_`).

## Building

The `Wgf` project links a staged libwgf variant (libwgf's `tools/stage_variant.py`): `WGF_OUT`
names one, or by default a libwgf checkout beside this repo is used. Its configurations take
these variants:

| BeefBuild | variant (default under `../libwgf/out/`) |
|---|---|
| `-config=Debug` | `linux-x64/debug` |
| `-config=Release` | `linux-x64/release` |
| `-config=Headless` | `linux-x64/debug-headless` (no window or GPU) |
| `-config=Debug -platform=wasm32` | `wasm32/debug` |
| `-config=Release -platform=wasm32` | `wasm32/release` |

For wasm32, BeefBuild needs the Emscripten path in its settings (`EmscriptenPath` in
`BeefSettings.toml`, or the IDE's Wasm settings).

```sh
cd examples/asteroids
BeefBuild -config=Headless
cd build/Headless_Linux64/Asteroids
LIBWGF_AUTOPILOT=../../../autopilot/playthrough.autopilot ./Asteroids   # wgf_autopilot: PASS
```

Each build copies `assets/` beside the program, as libwgf reads them from there, and a web
build also copies `web/index.html` (libwgf's page for this program). So
`build/Release_wasm32/Asteroids/` is the site, served as it is by any static server. The copies
are in `build/`, which git ignores.

`binding/test` builds the same way and prints PASS.

## Status

The binding passes its test natively (Linux x64) and as wasm32 under node, and Asteroids flies
its playthrough headless (0 of 11 expectations failed, 2501 frames). Its web release
(`-config=Release -platform=wasm32`) plays in a browser. There is no Windows or macOS
configuration yet, no hot reload, and no `check.py`.
