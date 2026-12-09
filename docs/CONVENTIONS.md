# Conventions

## Writing (Rob, 2026-12-01)

libwgf's writing rules (libwgf's docs/CONVENTIONS.md, "Writing"), which its bindings follow too.
They apply to this repo's prose: the README, docs, comments, the tools' messages, and the
binding's hand-written comments in `binding/Wgf/src/` and `llms.txt`. The API's own docs there come
from `binding/libwgf-api.json`, so they follow libwgf's wording when the pin moves.

- **Application, never program,** for what a developer builds on libwgf and runs: a game, an
  example, a benchmark, in any language. Its files are the application's. "Program" means only
  a GPU program (a shader's). A test is a test, and a tool a tool. Beef's own names stay as they
  are (`Program.bf`, `StartupObject = "Asteroids.Program"`).
- **Negate the verb** (not-negation), not a noun (no-negation): "doesn't ask for anything", not
  "asks nothing"; "doesn't need restoring", not "needs no restoring"; "doesn't have a desktop
  build", not "has no desktop build". "0 is none", for a handle, names a value and stays.
- **The precise verb,** Latinate, for what a call or a tool does, not a general Germanic verb
  used as if the API were a person: "accepts a path", not "takes a path"; "returns 0", not
  "gives 0 back"; "requires reload to be enabled", not "needs reload"; also "refuses",
  "expects", "provides", "reports". A Germanic verb stays where it is literal ("takes a
  second", "draws", "loads").

`examples/asteroids/web/index.html` is libwgf's page (`web/page.html`) for Asteroids. Its
wording is libwgf's, so it changes by copying libwgf's page again, not by editing it here.
