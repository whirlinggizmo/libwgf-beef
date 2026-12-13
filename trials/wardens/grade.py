#!/usr/bin/env python3
"""Grades one Wardens run as helix grades (its docs/trials/README.md, "Recording"): helix's
take_screenshots.py on the run's application, then, with --review, a fresh `claude -p` with
helix's review-brief.md, from the application's source and its screenshots, reading no notes.

    python3 trials/wardens/grade.py <run> [--helix <checkout>] [--who NAME]
        --title            only grading/title.png, to find the Play button on
        --click X,Y        every shot, Play clicked at X,Y
        --review           (with --click, or alone once the shots are there) the review
                           [--model sonnet]

The application is the run's Release build (`BeefBuild -config=Release` in the run, with
WGF_HOME the run's inputs' libwgf), build/Release_Linux64/wardens/wardens, which
take_screenshots.py runs as native/wardens, a link to it. The review brief is helix's with one
change: the source it names is the run's `.bf` files. It runs beside the run, not in it. Its
JSON result goes to grading/review.json, the grades to grading/grades.md. The review is a paid
`claude -p`, so it runs only when asked (--review).

--click's shots, all of a run's timed ones (redos included), are one quiet turn of the machine
(quiet-turn run --expect 10: one quiet run a run graded), as they are taken at set times.
--title's still, 4 s after start, isn't timed, and is taken on a private display without a turn.
After libwgf-zenc's trials/wardens/grade.py. Linux only. Python, standard library only.
"""
import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE_OLD = 'its `.c` and `.h` files, or its `.hx` files'
SOURCE_NEW = 'its `.bf` files under `src/`'
APP = Path('build') / 'Release_Linux64' / 'wardens' / 'wardens'


def review(run, helix, model):
    wardens = helix / 'docs' / 'trials' / 'templates' / 'wardens'
    brief = (wardens / 'review-brief.md').read_text(encoding='utf-8')
    if SOURCE_OLD not in brief:
        sys.exit("grade: helix's review-brief.md no longer names the source as expected; its change here is to be revised")
    brief = brief.replace(SOURCE_OLD, SOURCE_NEW).replace('{HELIX}', str(helix)).replace('{RUN}', str(run))
    env = {k: v for k, v in os.environ.items() if not k.startswith('CLAUDE')}
    with open(run / 'grading' / 'review.json', 'w') as out:
        code = subprocess.run(['claude', '-p', brief, '--model', model, '--output-format', 'json',
                               '--allowedTools', 'Read,Glob,Grep,Write'], cwd=run.parent, env=env, stdout=out).returncode
    grades = run / 'grading' / 'grades.md'
    print(grades.read_text(encoding='utf-8').strip().splitlines()[-1] if grades.exists() else 'grade: no grades.md')
    return code


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('run', type=Path)
    parser.add_argument('--helix', type=Path, default=ROOT.parent / 'helix')
    parser.add_argument('--model', default='sonnet')
    parser.add_argument('--who', default='libwgf-beef')
    parser.add_argument('--review', action='store_true')
    group = parser.add_mutually_exclusive_group()
    group.add_argument('--title', action='store_true')
    group.add_argument('--click')
    args = parser.parse_args()
    if not (args.title or args.click or args.review):
        parser.error('one of --title, --click or --review')
    run, helix = args.run.resolve(), args.helix.resolve()
    if args.title or args.click:
        if not (run / APP).exists():
            sys.exit(f'grade: {run / APP} is not there (build it: BeefBuild -config=Release in the run)')
        (run / 'native').mkdir(exist_ok=True)
        link = run / 'native' / 'wardens'
        if not link.is_symlink():
            link.symlink_to(Path('..') / APP)
        shots = [sys.executable, str(helix / 'docs' / 'trials' / 'tools' / 'take_screenshots.py'), str(run), '--helix', str(helix)]
        if args.click:
            shots += ['--click', args.click]
        queue = shutil.which('quiet-turn')
        if args.click and queue and 'machine' not in os.environ.get('QUIET_TURN_HELD', '').split(','):
            shots = [queue, 'run', '--who', args.who, '--expect', '10', '--note', f'Wardens grading shots {run.name}', '--'] + shots
        code = subprocess.run(shots, cwd=run).returncode
        if code != 0:
            return code
    return review(run, helix, args.model) if args.review else 0


if __name__ == '__main__':
    sys.exit(main())
