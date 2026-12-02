#!/usr/bin/env python3
"""The Wgf project's first build step: reports it, and fails, when WGF_HOME isn't set, isn't a
libwgf install location, or lacks the variant the build links. BeefBuild can't report it:
$(Env WGF_HOME) of an unset variable is an empty string, not an error.

    tools/need_wgf.py <platform>/<variant>      e.g. linux-x64/release

Python 3, standard library only.
"""

import os
import sys


def main():
    variant = sys.argv[1]
    home = os.environ.get('WGF_HOME')
    if not home:
        raise SystemExit('libwgf-beef: WGF_HOME is not set. Set it to an unpacked libwgf release, '
                         "or a libwgf checkout's dist/.")
    if not os.path.exists(os.path.join(home, 'libwgf-api.json')):
        raise SystemExit(f'libwgf-beef: WGF_HOME ({home}) does not appear to be a valid libwgf install '
                         'location: libwgf-api.json not found')
    lib = os.path.join(home, 'lib', *variant.split('/'), 'libwgf.a')
    if not os.path.exists(lib):
        raise SystemExit(f"libwgf-beef: WGF_HOME ({home}) doesn't have the {variant} variant: {lib} doesn't exist.")


if __name__ == '__main__':
    main()
