"""llms.txt, the Beef binding's index for agents (llmstxt.org), written by tools/gen_binding.py with
the declarations it links. Read whole at the start of a session, it answers "does libwgf have this,
and where": a line a header, grouped by what a game does with it, each linking that header's Beef
file (binding/Wgf/src/wgf_<name>.bf: its overview, types, enums and calls with their comments) and
stating what it is for.

The groups, each header's group and purpose, and the worked lines ("How do I...") are libwgf's,
from libwgf-api.json's index, the same in every binding's index; a worked line names its calls by
their C names, which are Beef's too. What is Beef's own: the opening, "Beef, not C" (what the
language changes, which the C names don't show), the links to this repository's guides, and the
examples. Everything linked is this repository's: a user of the binding never needs libwgf's docs.

A worked line links an example only where the binding has one of its own in Beef: a port of the
libwgf example libwgf-api.json names for it, under the same name in examples/. Keep the file small: every session
loads it whole. Standard library only."""
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[1]

# an example whose Program.bf's opening comment doesn't state what it is: its line, by hand
EXAMPLE_LINES = {
    'asteroids': 'A whole game: a scene file of prefabs, actions bound to keys, a gamepad and touch, collisions '
                 'as the world\'s events, sounds, a probe for its autopilot playthrough, and builds for Linux, the '
                 'web and Android.',
}


def first_sentence(text):
    flat = ' '.join(text.split())
    at = flat.find('. ')
    return flat[:at + 1] if at > 0 else flat


def examples(root=ROOT):
    """The binding's own examples, in Beef, {folder name: what it is}: each folder of examples/
    with a src/Program.bf, its line the first sentence of the comment it opens with. A port of a
    libwgf example has that example's name, so a worked line naming it links it."""
    found = {}
    for folder in sorted(p for p in (root / 'examples').iterdir() if (p / 'src' / 'Program.bf').exists()):
        lines = []
        for line in (folder / 'src' / 'Program.bf').read_text(encoding='utf-8').splitlines():
            if not line.startswith('//') or line.strip() == '//':
                break
            lines.append(line[2:].strip())
        found[folder.name] = EXAMPLE_LINES.get(folder.name) or first_sentence(' '.join(lines))
    return found


OPENING = '''# libwgf for Beef

> libwgf is a C framework for games, natively, on the web and on Android. This is its Beef binding: \
libwgf's whole C API under its C names. An application's project depends on the `Wgf` project \
(`binding/Wgf`), writes `using Wgf; using static Wgf.Api;`, and calls libwgf as C does \
(`wgf_actor_set_position(actor, x, y, z)`, `wgf_keyboard_is_down(WGF_KEY_SPACE)`). It starts in \
`Main` with `wgf_app_run(=> OnInit, => OnTick, => OnFrame, null, null)`, each callback a static \
method `static void OnTick(void* user)`.

This is the index: what libwgf has, by what a game does with it. Look here before writing something \
a game usually needs; it is likely a call. Each line links a header's Beef file (its overview, \
types, enums, and every call with its doc comment) and states what it is for.

- [Building and running](README.md#building): `WGF_HOME`, BeefBuild's configurations for Linux, \
the web and Android, and a headless autopilot run; [Android](README.md#android): `tools/android.py`.
- [Scene files](docs/scene-files.md): the `wgf-scene` format, for actors, prefabs and whole scenes \
written as files.
- [Autopilot files](docs/autopilot-files.md): the `wgf-autopilot` format, which plays a game \
headless and checks what it publishes with probes.
- [Examples, in Beef](#examples-in-beef): Asteroids, a whole game, and a port of each example a \
worked line below names, to copy from.

## Beef, not C

- **Handles** (`wgf_actor_t`, `wgf_texture_t`, ...) are `uint32` typealiases; 0 is none. **Enums** \
are Beef enums, each value also a constant under its C name (`WGF_KEY_SPACE`); a flags enum's \
(`wgf_*_flag_t`) are `uint32`, combined with `|`: `wgf_window_set_flags(WGF_WINDOW_FLAG_MSAA | \
WGF_WINDOW_FLAG_VSYNC_OFF)`.
- **Strings** are `char8*`: pass a Beef `String` or a literal as it is. A string a call returns is \
libwgf's: copy it (`scope String(text)`) to keep it past the next call.
- **Arrays** cross as a pointer and a count, a fixed-size array as `&array`: \
`int32[256] events = ?; int32 n = wgf_world_pop_events(&events, 256);`. The math values \
(`wgf_vec2_t`, `wgf_vec3_t`, `wgf_quat_t`, ...) are structs, returned by value \
(`wgf_vec3_t at = wgf_camera3d_world_to_screen(camera, x, y, z);`) and made from their fields \
in order (`wgf_vec4_t rect = .(x, y, w, h);`, the same as `wgf_vec4_make`).
- **Callbacks** are `function void(void* user)`: pass a static method, `=> OnFrame`.
- **Behaviors** (`wgf_behavior.h`) are named and given parameters by libwgf, but run by the game: \
the binding doesn't have a runtime that calls them. Each tick, take the world's events \
(`wgf_world_pop_events`: a behavior's CREATED and DESTROYED, its colliders' triggers) and call \
your own code for them, as Asteroids does (`TakeEvents`). Before ticking an actor's behavior, check \
`wgf_actor_is_enabled_in_tree` (and `wgf_actor_is_paused_in_tree`, if it shouldn't run while paused), as \
libwgf's own runtime does.
- **Logging:** `wgf_log_message(WGF_LOG_LEVEL_INFO, text)`. The variadic `wgf_log_format` and the macros \
(`wgf_log_info`) aren't bound: format with Beef first (`scope String()..AppendF(...)`).
'''


def index(api, header_files):
    """llms.txt's text: `api` is gen_binding's, header_files {header: its file, from the root}."""
    own = examples()
    lines = [OPENING, '## How do I...', '']
    for entry in api.index.get('how', []):
        name = entry.get('example', '')
        shown = f' Example: [{name}](examples/{name}/).' if name in own else ''
        lines.append(f'- **{entry["task"]}**: {entry["how"]}.{shown}')
    for title in api.index.get('groups', []):
        headers = sorted((h for h in api.headers if api.header_info[h].get('group') == title),
                         key=lambda h: PurePosixPath(h).name)
        if not headers:
            continue
        lines += ['', f'## {title}', '']
        for header in headers:
            name, purpose = PurePosixPath(header).name, api.header_info[header].get('purpose', '')
            link = f'[{name}]({header_files[header]})'
            lines.append(f'- {link}: {purpose}' if purpose else f'- {link}')
    lines += ['', '## Examples, in Beef', '']
    for name, what in own.items():
        lines.append(f'- [{name}](examples/{name}/): {what}')
    return '\n'.join(lines) + '\n'
