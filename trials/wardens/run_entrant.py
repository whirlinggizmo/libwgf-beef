#!/usr/bin/env python3
"""Runs one entrant of helix's Wardens trial in Beef on libwgf: a fresh `claude -p` building the
game from helix's spec alone, with what a user of libwgf-beef is given (a small Beef workspace on
the binding's Wgf project, the binding's llms.txt, its Beef files and examples), under the
conditions of the trial's earlier entrants (libwgf's tools/run_entrant.py, and libwgf-zenc's
trials/wardens/run_entrant.py, which this follows), so its cost and grade read beside theirs.

    python3 trials/wardens/run_entrant.py <entrant> --inputs <dir> [--helix <checkout>]
        [--model sonnet] [--hours 3] [--command CMD]

A trial's runs go in ~/projects/local/trials/libwgf-beef/<date>-wardens/ (each binding's in
~/projects/local/trials/<binding>/): its entrants beef.001, beef.002, ..., --inputs its inputs/.

--inputs names what the trial's entrants share, read-only, made at the first run if it isn't
there yet:
- libwgf-beef/: this repository's HEAD (git archive: without its history, which the entrant
  would read), less trials/;
- libwgf/: the libwgf WGF_HOME names, its parts a native build reads (bin/, include/,
  shaders/, lib/linux-x64/, and the files at its root), copied, so a restaging of WGF_HOME
  doesn't change it under the entrant; its libwgf-api.json must be the one libwgf-beef is pinned to;
- pins.txt: libwgf-beef's commit, libwgf's VERSION and api_digest, and Beef's commit.

Beef is the checkout BeefBuild was built from (BEEF, default ~/projects/github/robknopf/Beef: its
IDE/dist/BeefBuild, and BeefLibs/corlib, its standard library), read-only to the entrant.

The entrant's directory is created (it must not be there yet unless --command is given): a Beef
workspace named wardens (BeefSpace.toml, BeefProj.toml, src/Program.bf, a starting application),
its Wgf project the inputs' binding/Wgf, with helix's spec.md and assets/
(docs/trials/templates/wardens/, unchanged) and brief.md, this directory's, its {DIR} the
directory, {NAME} the game's name, {HOME} the copied libwgf, {WGFBEEF} the copied libwgf-beef and
{BEEF} Beef's checkout. A directory inside a git repository is refused, as the entrant would read
its commits.

The entrant runs in a bubblewrap sandbox, as libwgf's ran: an empty home with the Claude Code
binary, the toolchains and Beef read-only, the inputs read-only, and only ~/.claude (its
session), its directory and its saves (.home/<name> beside it) writable; ~/.claude.json copied
in. /dev's devices, the user's /run sockets and /tmp are hidden but for a private display's
socket (helix's private_display, Xvfb drawn by Mesa on the CPU), without sound. The JSON result
(usage, cost, turns, duration) goes to result.json, stderr to stderr.log, the start and end to
run.log, each with quiet-turn's status (what ran beside it). An entrant stopped at its deadline
writes no result of its own: result.json is then made from its session's transcript
(~/.claude/projects), its assistant messages and tokens, without a cost or claude's turns.
transcript.json has the whole session's totals from its transcript (assistant messages, tokens,
first and last times) for every run, as result.json has only the last turn's when the session
was woken after it finished.

A run is a trial build of quiet-turn's (`quiet-turn build --trial`, ~/.local/bin; --who names the
run's session, libwgf-beef by default): up to 3 trials run at once, beside builds and never during a
machine turn (Rob, 2026-12-11; libwgf's runner queued each trial for the whole machine, c5cb6e4b).
--expect is 45 minutes, a run having taken about 20. Its wall-clock time is therefore not
comparable with a run that had the machine to itself: note how many trials ran beside it. Where
quiet-turn isn't installed, or the caller holds the machine's turn already (QUIET_TURN_HELD), it
runs at once.

--command runs a shell command in the entrant's environment in place of claude, to check the
harness, without waiting for a turn. Linux only (bubblewrap, Xvfb). Python, standard library only.
"""
import argparse
import json
import os
import shutil
import subprocess
import sys
from datetime import datetime
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
NAME = 'wardens'
FREE_GB = 20  # the disk a run requires free: its builds
BEEF = Path(os.environ.get('BEEF', Path.home() / 'projects' / 'github' / 'robknopf' / 'Beef'))
LIBWGF_PARTS = ('bin', 'include', 'shaders', 'lib/linux-x64')
SPACE = """FileVersion = 1
Projects = {{{NAME} = {{Path = "."}}, Wgf = {{Path = "{WGFBEEF}/binding/Wgf"}}}}

[Workspace]
StartupProject = "{NAME}"
"""
PROJECT = """FileVersion = 1
Dependencies = {{corlib = "*", Wgf = "*"}}

[Project]
Name = "{NAME}"
StartupObject = "Wardens.Program"

# Each build puts assets/ beside the application, as libwgf reads them from there
# (wgf_asset_set_host("assets")).
[Configs.Debug.Linux64]
PostBuildCmds = ["CopyFilesIfNewer(\\"$(ProjectDir)/assets/*\\", \\"$(TargetDir)/assets\\")"]

[Configs.Release.Linux64]
PostBuildCmds = ["CopyFilesIfNewer(\\"$(ProjectDir)/assets/*\\", \\"$(TargetDir)/assets\\")"]
"""
PROGRAM = """// A starting application: a window, cleared, with a line of text. Replace it.

using System;
using Wgf;
using static Wgf.Api;

namespace Wardens;

class Program
{{
	static void Init(void* user)
	{{
		wgf_asset_set_host("assets"); // the game's files, beside the application
		wgf_render_set_clear_color(wgf_color_make(12, 14, 22, 255));
	}}

	static void Frame(void* user)
	{{
		wgf_draw_text(0, "{NAME}", 12, 12, 20, WGF_COLOR_WHITE);
	}}

	public static int Main(String[] args)
	{{
		wgf_window_set_title("{NAME}");
		wgf_window_set_size(1280, 720);
		return wgf_app_run(=> Init, null, => Frame, null, null) ? 0 : 1;
	}}
}}
"""


def log(entrant, line):
    with open(entrant / 'run.log', 'a', encoding='utf-8') as f:
        f.write(datetime.now().astimezone().isoformat(timespec='seconds') + ' ' + line + '\n')


def transcript_totals(entrant):
    """What an entrant's session did, summed from its transcript, the newest under ~/.claude/projects
    for its directory (Claude Code names that directory for the path, each character but a letter
    or a digit a hyphen): its assistant messages, each counted once (not claude's num_turns:
    beef.001 had 54 to its 64), its tokens, and its first and last entries' times."""
    import re
    folder = Path.home() / '.claude' / 'projects' / re.sub(r'[^A-Za-z0-9]', '-', str(entrant))
    transcripts = sorted(folder.glob('*.jsonl'), key=lambda p: p.stat().st_mtime) if folder.is_dir() else []
    usage = {'input_tokens': 0, 'output_tokens': 0, 'cache_creation_input_tokens': 0, 'cache_read_input_tokens': 0}
    seen, first, last = set(), None, None  # a message written in several entries, a content block each, is counted once
    if transcripts:
        for line in transcripts[-1].read_text(encoding='utf-8', errors='replace').splitlines():
            try:
                entry = json.loads(line)
            except ValueError:
                continue
            if not isinstance(entry, dict):
                continue
            first, last = first or entry.get('timestamp'), entry.get('timestamp') or last
            message = entry.get('message')
            if entry.get('type') != 'assistant' or not isinstance(message, dict) or message.get('id') in seen:
                continue
            seen.add(message.get('id'))
            for key in usage:
                usage[key] += int((message.get('usage') or {}).get(key) or 0)
    return {'assistant_messages': len(seen), 'usage': usage, 'first': first, 'last': last,
            'transcript': str(transcripts[-1]) if transcripts else None}


def from_transcript(entrant, hours):
    """result.json for an entrant stopped at its deadline, which wrote none, as libwgf's runner
    makes it (ba657276): its transcript's totals, num_turns and its cost unknown (no price is kept here)."""
    result = {'type': 'result', 'subtype': 'error_timeout', 'is_error': True, 'duration_ms': int(hours * 3600 * 1000),
              'num_turns': None, 'total_cost_usd': None, **transcript_totals(entrant),
              'note': 'stopped at its deadline: made by run_entrant.py from the transcript'}
    (entrant / 'result.json').write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8')


def log_queue(entrant):
    """quiet-turn's status into run.log, so the results can say what ran beside the entrant."""
    queue = shutil.which('quiet-turn')
    if queue:
        status = subprocess.run([queue, 'status'], capture_output=True, text=True).stdout
        log(entrant, 'quiet-turn status:\n' + ''.join('    ' + l + '\n' for l in status.splitlines()).rstrip('\n'))


def git(repo, *args):
    return subprocess.run(['git', '-C', str(repo), *args], capture_output=True, text=True).stdout.strip()


def make_inputs(inputs):
    """The inputs the entrants share: libwgf-beef's HEAD, a copy of WGF_HOME's native parts, and the pins."""
    home = Path(os.environ.get('WGF_HOME', ''))
    if not (home / 'libwgf-api.json').exists():
        sys.exit('run_entrant: WGF_HOME names the libwgf the inputs are copied from')
    if git(ROOT, 'status', '--porcelain'):
        sys.exit('run_entrant: libwgf-beef has uncommitted changes; the inputs are its HEAD')
    digest = json.loads((home / 'libwgf-api.json').read_text(encoding='utf-8')).get('api_digest', '?')
    pinned = json.loads((ROOT / 'binding' / 'libwgf-api.json').read_text(encoding='utf-8')).get('api_digest')
    if digest != pinned:
        sys.exit(f"run_entrant: WGF_HOME's API is {digest}, libwgf-beef is pinned to {pinned}")
    (inputs / 'libwgf-beef').mkdir(parents=True)
    archive = subprocess.run(['git', '-C', str(ROOT), 'archive', 'HEAD'], capture_output=True, check=True).stdout
    subprocess.run(['tar', '-x', '-C', str(inputs / 'libwgf-beef')], input=archive, check=True)
    shutil.rmtree(inputs / 'libwgf-beef' / 'trials')  # the trial's own, which a user doesn't have
    for part in LIBWGF_PARTS:
        shutil.copytree(home / part, inputs / 'libwgf' / part)
    for f in home.iterdir():
        if f.is_file():
            shutil.copy(f, inputs / 'libwgf' / f.name)
    (inputs / 'pins.txt').write_text(f'libwgf-beef {git(ROOT, "rev-parse", "--short", "HEAD")}\n'
                                     f'libwgf {(home / "VERSION").read_text().strip()} api_digest {digest}\n'
                                     f'Beef {git(BEEF, "rev-parse", "--short", "HEAD")}\n', encoding='utf-8')


def make(entrant, inputs, helix):
    """The entrant's directory: a Beef workspace on the inputs' Wgf, helix's spec and assets, the brief."""
    wgfbeef, home = inputs / 'libwgf-beef', inputs / 'libwgf'
    wardens = helix / 'docs' / 'trials' / 'templates' / 'wardens'
    (entrant / 'src').mkdir(parents=True)
    (entrant / 'BeefSpace.toml').write_text(SPACE.format(NAME=NAME, WGFBEEF=wgfbeef), encoding='utf-8')
    (entrant / 'BeefProj.toml').write_text(PROJECT.format(NAME=NAME), encoding='utf-8')
    (entrant / 'src' / 'Program.bf').write_text(PROGRAM.format(NAME=NAME), encoding='utf-8')
    shutil.copytree(wardens / 'assets', entrant / 'assets')
    shutil.copy(wardens / 'spec.md', entrant / 'spec.md')
    brief = (HERE / 'brief.md').read_text(encoding='utf-8')
    for key, value in (('{DIR}', entrant), ('{NAME}', NAME), ('{HOME}', home), ('{WGFBEEF}', wgfbeef), ('{BEEF}', BEEF)):
        brief = brief.replace(key, str(value))
    (entrant / 'brief.md').write_text(brief, encoding='utf-8')


def sandbox(entrant, inputs, claude_json):
    """bubblewrap's arguments: libwgf's entrant's walls, Beef and the inputs read-only."""
    home = Path.home()
    args = ['bwrap', '--ro-bind', '/', '/', '--dev', '/dev', '--proc', '/proc', '--tmpfs', '/tmp', '--ro-bind', '/tmp/.X11-unix',
            '/tmp/.X11-unix', '--tmpfs', f'/run/user/{os.getuid()}', '--tmpfs', str(home)]
    for path in (home / '.local/bin', home / '.local/share/claude', home / 'toolchains', BEEF, inputs):
        if path.exists():
            args += ['--ro-bind', str(path), str(path)]
    for path in (home / '.claude', entrant, entrant.parent / '.home' / entrant.name):
        args += ['--bind', str(path), str(path)]
    return args + ['--file', str(claude_json.fileno()), str(home / '.claude.json'), '--unshare-pid', '--die-with-parent',
                   '--chdir', str(entrant), '--']


def environment(entrant, inputs, display):
    """The private display's environment, without sound, D-Bus, or a parent session; WGF_HOME the
    copied libwgf, BeefBuild on the PATH, and saves and a cache of the entrant's own."""
    env = dict(os.environ, DISPLAY=display['DISPLAY'], LIBGL_ALWAYS_SOFTWARE='1', XDG_SESSION_TYPE='x11',
               WGF_HOME=str(inputs / 'libwgf'))
    # and every one of Claude Code's own session variables (CLAUDECODE, CLAUDE_CODE_*, ...), so the entrant
    # starts as a session of its own, not a child of this one: libwgf's list of them missed newer ones
    for k in [k for k in env if k in ('XAUTHORITY', 'WAYLAND_DISPLAY', 'DBUS_SESSION_BUS_ADDRESS') or k.startswith('CLAUDE')]:
        env.pop(k)
    env['PATH'] = f'{BEEF / "IDE" / "dist"}{os.pathsep}{env.get("PATH", "")}'
    home = entrant.parent / '.home' / entrant.name
    env.update(XDG_DATA_HOME=str(home / 'data'), XDG_CACHE_HOME=str(home / 'cache'))
    (home / 'data').mkdir(parents=True, exist_ok=True)
    (home / 'cache').mkdir(parents=True, exist_ok=True)
    alsa = home / 'alsa.conf'
    alsa.write_text('pcm.!default { type null }\n', encoding='utf-8')
    env.update(PULSE_SERVER='unix:/nonexistent', ALSA_CONFIG_PATH=str(alsa))
    return env


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('entrant', type=Path)
    parser.add_argument('--inputs', type=Path, required=True)
    parser.add_argument('--helix', type=Path, default=ROOT.parent / 'helix', help="helix's checkout (its Wardens template)")
    parser.add_argument('--model', default='sonnet')
    parser.add_argument('--hours', type=float, default=3)
    parser.add_argument('--command')
    parser.add_argument('--who', default='libwgf-beef', help="the session the run is quiet-turn's (libwgf-beef's by default)")
    args = parser.parse_args()
    queue = shutil.which('quiet-turn')
    if (queue and not args.command and 'machine' not in os.environ.get('QUIET_TURN_HELD', '').split(',')
            and not os.environ.get('WARDENS_QUEUED')):
        os.environ['WARDENS_QUEUED'] = '1'   # the runner quiet-turn starts doesn't queue again
        os.execv(queue, [queue, 'build', '--trial', '--who', args.who, '--expect', '45', '--note', f'Wardens entrant {args.entrant.name}', '--',
                         sys.executable, os.path.abspath(sys.argv[0]), *sys.argv[1:]])
    entrant, inputs, helix = args.entrant.resolve(), args.inputs.resolve(), args.helix.resolve()
    if not (helix / 'docs/trials/templates/wardens/spec.md').exists():
        sys.exit(f"run_entrant: {helix} doesn't have docs/trials/templates/wardens/spec.md (helix's checkout: --helix)")
    if not (BEEF / 'IDE' / 'dist' / 'BeefBuild').exists():
        sys.exit(f'run_entrant: no BeefBuild in {BEEF}/IDE/dist (BEEF names the Beef checkout)')
    if not shutil.which('bwrap') or not shutil.which('Xvfb'):
        sys.exit('run_entrant: requires bubblewrap (bwrap) and Xvfb')
    for path in (entrant, inputs):
        probe = path if path.exists() else path.parent
        probe.mkdir(parents=True, exist_ok=True)
        if subprocess.run(['git', '-C', str(probe), 'rev-parse'], capture_output=True).returncode == 0:
            sys.exit(f'run_entrant: {path} is inside a git repository, whose commit messages the entrant would read')
    free = shutil.disk_usage(entrant.parent).free
    if free < FREE_GB * 2**30:
        sys.exit(f'run_entrant: {free / 2**30:.1f} GB free; an entrant requires {FREE_GB}')
    if not inputs.exists():
        make_inputs(inputs)
    if not entrant.exists():
        make(entrant, inputs, helix)
    elif not args.command:
        sys.exit(f'run_entrant: {entrant} is there already; an entrant starts from a directory of its own')

    sys.path.insert(0, str(helix / 'tools'))
    from private_display import private_display
    with private_display(1280, 720) as display:
        env = environment(entrant, inputs, display)
        with open(Path.home() / '.claude.json', 'rb') as claude_json:
            wrap = sandbox(entrant, inputs, claude_json)
            fds = (claude_json.fileno(),)
            if args.command:
                return subprocess.run(wrap + ['bash', '-c', args.command], env=env, pass_fds=fds).returncode
            log(entrant, 'start')
            log_queue(entrant)
            brief = (entrant / 'brief.md').read_text(encoding='utf-8')
            # --tools limits the session to these (Rob's, 2026-12-11, after beef.002 used Monitor);
            # --allowedTools alone only pre-approved them
            tools = 'Bash,Read,Write,Edit,Glob,Grep'
            command = ['claude', '-p', brief, '--model', args.model, '--output-format', 'json',
                       '--tools', tools, '--allowedTools', tools]
            with open(entrant / 'result.json', 'w') as out, open(entrant / 'stderr.log', 'w') as err:
                try:
                    code = subprocess.run(wrap + command, env=env, stdout=out, stderr=err, pass_fds=fds,
                                          timeout=args.hours * 3600).returncode
                except subprocess.TimeoutExpired:
                    code = 'timeout'
            if code == 'timeout':  # result.json closed, empty: made from the transcript
                from_transcript(entrant, args.hours)
            # claude -p prints the result of the session's last turn only, and a turn after it had
            # finished (beef.002: a Monitor it had set expiring) left result.json with that turn's
            # numbers alone (num_turns 1, 1.1 s), so the whole session's are kept beside it
            (entrant / 'transcript.json').write_text(json.dumps(transcript_totals(entrant), indent=2) + '\n',
                                                     encoding='utf-8')
            log(entrant, f'end exit {code}')
            log_queue(entrant)
    return 0


if __name__ == '__main__':
    sys.exit(main())
