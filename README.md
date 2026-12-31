# libwgf-beef

libwgf's [Beef](https://www.beeflang.org/) binding: [libwgf](https://github.com/whirlinggizmo/libwgf)
from Beef, in a repo of its own (libwgf doesn't know about it). Laid out after libwgf-daslang and
libwgf-zenc.

- **The index** (`llms.txt`): what libwgf has, by what a game does with it, a line a header,
  each linking that header's Beef file; then what Beef changes from C, and the guides. An agent
  (or a developer) reads it first. `AGENTS.md` points coding agents to it.
- **The binding** (`binding/Wgf/`): a Beef library project with libwgf's whole C API under its C
  names (`src/`: `Api.bf`, and a file a header, `wgf_sprite.h`'s in `wgf_sprite.bf`, its overview,
  types, enums and calls), and what an application requires to link it. An application depends on
  the `Wgf` project and writes `using Wgf; using static Wgf.Api;`.
- **The file formats' guides** (`docs/scene-files.md`, `docs/autopilot-files.md`): libwgf's, copied
  when the pin moves.
- **The generator** (`tools/gen_binding.py`, with `tools/beefbinding.py` and `tools/beefllms.py`):
  writes `src/`, `wgf_inline.c` and `llms.txt` from `binding/libwgf-api.json`, libwgf's API as the libwgf it's pinned to
  ships it (`libwgf-api.json`); `--wgf "$WGF_HOME"` moves the pin, `--check`
  reports whether anything is stale.
- **The test** (`binding/test/`): calls that cross by value both ways, enums, constants and a
  stock color. It prints PASS.
- **Examples** (`examples/`): each a Beef project of its own, its assets beside it, built as
  Asteroids is (below), with a smoke autopilot (`autopilot/smoke.autopilot`).
  - `asteroids/`: libwgf-daslang's Asteroids in Beef, function for function, with libwgf's
    assets and autopilot playthrough.
  - `ecs-scene-from-file/`, `ecs-scenes/`, `gfx-model/`, `ui-pinned/`, `ui-widgets/`: libwgf's C
    examples of the same names, ported line for line, the ones llms.txt's worked lines name. Each
    draws what libwgf's does, compared screenshot to screenshot.
  - `gfx-scroll/`: libwgf's C example of that name, ported the same way: clips
    (`wgf_clip2d`) and a border (`wgf_draw_border`) on a 2D layer.
  - `gfx-layers/`: libwgf's C example of that name, ported the same way: a weapon's 3D layer
    drawn over the world's, its depth cleared first (`wgf_layer3d_set_depth_cleared`).
  - `gfx-placeholder/`: libwgf's C example of that name, ported the same way: two textures whose
    files aren't there, drawn as the game's own placeholder (`wgf_render_set_placeholder`).
  - `gfx-blend-space/`: libwgf's C example of that name, ported the same way: a character's runs
    blended by its way and speed (`wgf_blend_space`), with animation events at its footfalls and strike.
  - `ecs-arcade3d-level/`: libwgf's C example of that name, ported the same way: a capsule arcade
    body (`wgf_arcade3d_set_capsule`) walking a level whose collider is its triangles (`wgf_collider_set_mesh`).
  - `nav-click-to-move/`: libwgf's C example of that name, ported the same way: a navmesh
    (`wgf_navmesh`) built from a level's models, and a hero walking the paths found on it.
  - `gfx-bloom/`: libwgf's C example of that name, ported the same way: lamps and a fire's sparks
    glowing in the dark (`wgf_layer3d_set_bloom`), and the 3D layer's contrast, saturation, and color filter.
  - `gfx-decals/`: libwgf's C example of that name, ported the same way: wet paint splashed on a floor
    and what stands on it, and a circling marker that glows (`wgf_decal3d`), their pictures made in the example.
  - `gfx-lit-particles/`: libwgf's C example of that name, ported the same way: gray smoke and dust in a
    dark room, colored by the lamps that circle through it (`wgf_emitter3d_set_lit`).
  - `gfx-wounds/`: libwgf's C example of that name, ported the same way: two robots, and wounds that stay
    where they were made as the robots move, each a decal under the nearest joint (`wgf_model_find_node`).
  - `gfx-fog/`: libwgf's C example of that name, ported the same way: a colonnade whose far end is lost
    in fog, with a haze and a mist on its floor to turn on and off (`wgf_layer3d_set_linear_fog`).
  - `gfx-light-volume/`: libwgf's C example of that name, ported the same way: 12 rooms with 72 lamps,
    baked into a grid that lights what moves through them (`wgf_light_volume_bake`), or live.
  - `gfx-particles/`: libwgf's C example of that name, ported the same way: a fountain, sparks, a campfire,
    confetti, and more (`wgf_emitter3d`, `wgf_emitter2d`), and a shockwave thrown outward (`wgf_emitter3d_set_normal_velocity`).

## How the types cross

- **Handles** (`wgf_actor_t`, ...), `wgf_handle_t` and `wgf_color_t`: typealiases of `uint32`. 0
  is none.
- **Enums:** Beef enums over `int32`. Each value is also a constant in `Wgf.Api` under its C name,
  so `wgf_keyboard_is_down(WGF_KEY_SPACE)` reads as it does in C. A flags enum's values
  (those of a `wgf_*_flag_t`, such as `wgf_window_flag_t`) are `uint32` constants, combined with `|` and
  passed as the number the call takes: `wgf_window_set_flags(WGF_WINDOW_FLAG_MSAA | WGF_WINDOW_FLAG_VSYNC_OFF)`.
- **The math values** (`wgf_vec2_t`, `wgf_vec3_t`, `wgf_vec4_t`, `wgf_quat_t`, `wgf_mat4_t`):
  `[CRepr]` structs with the header's fields, passed and returned by value as C does. Each but
  `wgf_mat4_t` also has a constructor taking its fields in order: `wgf_vec3_t at = .(x, y, z);`
  (`.()` is zeroed), the same as `wgf_vec3_make(x, y, z)`.
- **Strings:** `char8*`; a Beef `String` converts implicitly. A string a call returns is libwgf's:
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

The `Wgf` project links the libwgf that `WGF_HOME` names: an unpacked libwgf release, or a
libwgf checkout's staged `dist/`. It must be set: the build's first step (`tools/need_wgf.py`)
reports when it isn't set, isn't a libwgf install location, or lacks the variant the configuration links. Its
configurations link these variants, from `$WGF_HOME/lib/`:

| BeefBuild | variant |
|---|---|
| `-config=Debug` | `linux-x64/debug` |
| `-config=Release` | `linux-x64/release` |
| `-config=Headless` | `linux-x64/debug-headless` (without a window or GPU) |
| `-config=Debug -platform=wasm32` | `wasm32/debug` |
| `-config=Release -platform=wasm32` | `wasm32/release` |
| `-config=Debug -platform=aarch64-none-linux-android26` | `android-arm64/debug` |
| `-config=Release -platform=aarch64-none-linux-android26` | `android-arm64/release` |

For wasm32, BeefBuild requires the Emscripten path in its settings (`EmscriptenPath` in
`BeefSettings.toml`, or the IDE's Wasm settings).

```sh
export WGF_HOME=/path/to/libwgf/dist
cd examples/asteroids
BeefBuild -config=Headless
cd build/Headless_Linux64/Asteroids
LIBWGF_AUTOPILOT=../../../autopilot/playthrough.autopilot ./Asteroids   # wgf_autopilot: PASS
```

### Android

On Android (64-bit ARM, Android 8.0 or later), BeefBuild writes the application as a static
library, and its last build step, `tools/android.py link`, links it as `lib<name>.so`, the
library Android's NativeActivity loads. It includes `binding/Wgf/android_main.c`, the C `main`
that libwgf calls, which starts Beef's runtime and runs `Program.Main`. Beef doesn't provide a
runtime built for Android, so the tool builds one from the sources of the Beef that BeefBuild
belongs to (so BeefBuild must be built from a Beef checkout), once, in a per-user cache.

It requires the NDK that libwgf pins (`$WGF_HOME/cmake/android-ndk-version.txt`), found from
`ANDROID_NDK_ROOT` or the SDK `ANDROID_HOME` names, and CMake and Ninja. `tools/android.py run`
packs the build with libwgf's `tools/pack_apk.py`, installs it on the device adb sees, and
starts it. With `--autopilot` (a debug build only) it runs a playthrough and exits 0 when it
passes:

```sh
cd examples/asteroids
BeefBuild -config=Debug -platform=aarch64-none-linux-android26
python3 ../../tools/android.py run build/Debug_aarch64-none-linux-android26/Asteroids \
    --autopilot autopilot/playthrough.autopilot   # wgf_autopilot: PASS
```

On a device with touch, Asteroids shows its own controls: a stick on the left half that turns
the ship, and thrust and fire buttons at the bottom right.

Each build copies `assets/` beside the application, as libwgf reads them from there. It also
ships what libwgf's rule says an application ships (libwgf's `docs/BINDINGS.md`, "Shipping an
application"):

- **libwgf's notices**, `THIRD_PARTY_NOTICES.md`, go with every application as
  `libwgf-THIRD_PARTY_NOTICES.md`: beside a desktop executable (by `wgf_ship.cmake`, below) or
  a web build's page, and in an APK's `assets/`, where `tools/android.py run` has libwgf's
  `tools/pack_apk.py` put them.
- **MsQuic** goes with an application that makes a WebTransport session (`wgf_webtransport.h`).
  - A desktop build's last step runs libwgf's `$WGF_HOME/cmake/wgf_ship.cmake` on the
    executable. It places the notices, and copies the variant's `libmsquic.so` beside the
    executable when the executable names it. libwgf looks there first. The step removes a copy
    the executable no longer needs.
  - On Android, `tools/android.py run` packs MsQuic into the APK.
  - No example here makes a session.

So the desktop configurations need CMake. A web build also copies `web/index.html` (libwgf's
page for this application), so `build/Release_wasm32/Asteroids/` is the site, served as it is
by any static server. The copies are in `build/`, which git ignores.

To ship your own Beef application the same way, copy an example's `PostBuildCmds`.

`binding/test` builds the same way and prints PASS. Its network check runs against libwgf's test
server, `$WGF_HOME/bin/linux-x64/wgf-echo`. `tools/net_test.py` starts the server with its test
certificate and runs the test's Headless build against it. The test opens a WebSocket and a
WebTransport session, checks that what it sends comes back, and checks each one's close code.
The Headless build ships MsQuic beside the test, as above:

```sh
python3 tools/net_test.py --build   # PASS
```

## Status

The binding passes its test natively (Linux x64) and as wasm32 under node, and Asteroids flies
its playthrough headless (0 of 11 expectations failed, 2501 frames) and on an Android phone (a
moto g power 2021, debug). The other examples pass their smoke runs, headless and in a window. Its web release (`-config=Release -platform=wasm32`) plays in a
browser. It doesn't have a Windows or macOS configuration yet, hot reload, or a `check.py`.

## License

[zlib](LICENSE), as libwgf is. An application built with libwgf also ships libwgf's
`THIRD_PARTY_NOTICES.md`; each example's build ships it as `libwgf-THIRD_PARTY_NOTICES.md`
(Building, above).
