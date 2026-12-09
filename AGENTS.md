# For agents

Read `llms.txt` first: what libwgf has, by what a game does with it, each line linking that
header's Beef file (binding/Wgf/src/). Before writing something a game usually needs, look there:
it is likely a call. Its "Beef, not C" section states what the language changes.

- Generated, never edited by hand: `binding/Wgf/src/`, `binding/Wgf/wgf_inline.c`, `llms.txt`,
  and `docs/scene-files.md` and `docs/autopilot-files.md`. Change `tools/` and run
  `tools/gen_binding.py`; `--check` reports what is stale.
- Building and running: README.md, "Building". Writing: docs/CONVENTIONS.md.
