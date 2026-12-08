#!/usr/bin/env python3
"""A Beef application on Android (android-arm64): links it, then packs, installs, and runs it.

    tools/android.py link --name NAME --variant debug|release --build-dir DIR --beef BEEFPATH
    tools/android.py run DIR [--autopilot FILE] [--size WxH] [--timeout SECONDS]

link is the last build step of an application's aarch64-none-linux-android26 configurations,
where BeefBuild writes the application as a static library (DIR/NAME.a) and doesn't link it.
It links DIR/lib<name>.so, the library NativeActivity loads: the application's Beef code,
binding/Wgf's android_main.c (the C main libwgf calls) and wgf_inline.c, libwgf's library
for the variant, and Beef's runtime. Beef doesn't ship a runtime built for Android, so link
builds one from Beef's sources (BEEFPATH/../../BeefRT, with BeefBuild's $(BeefPath) as
BEEFPATH) into this tool's per-user cache, once, and again only when those sources change.
The runtime is built without libffi, which only reflection's dynamic calls use.

run packs DIR (its lib<name>.so, and its assets/ as the APK's assets) with libwgf's
tools/pack_apk.py as org.libwgf.beef.<name>, installs it on the device adb sees, and starts it.
With --autopilot it copies FILE into the application's files directory (adb run-as, so a
debug build only), starts the application with that path as the intent's autopilot extra
(--es autopilot), which libwgf runs, waits for the autopilot's PASS or FAIL in the log, and
exits 0 for PASS, 1 otherwise.

It requires WGF_HOME, the NDK libwgf pins (WGF_HOME/cmake/android-ndk-version.txt), found as
libwgf finds it: $ANDROID_NDK_ROOT, else ndk/<version> in the SDK ($ANDROID_HOME, else
$ANDROID_SDK_ROOT); and for run, libwgf's tools/pack_apk.py (WGF_HOME/tools, or a checkout's
tools beside its dist/), adb, and a device. Python 3, standard library only.
"""

import argparse
import os
import platform
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

TRIPLE = 'aarch64-linux-android26'
REPO = Path(__file__).resolve().parents[1]
WGF = REPO / 'binding' / 'Wgf'


def fail(message):
    raise SystemExit(f'android.py: {message}')


def wgf_home():
    home = os.environ.get('WGF_HOME')
    if not home:
        fail("WGF_HOME is not set. Set it to an unpacked libwgf release, or a libwgf checkout's dist/.")
    return Path(home)


def sdk():
    for name in ('ANDROID_HOME', 'ANDROID_SDK_ROOT'):
        if os.environ.get(name):
            return Path(os.environ[name])
    return None


def ndk():
    """The NDK libwgf pins, found as libwgf's cmake/android.cmake finds it."""
    pin_file = wgf_home() / 'cmake' / 'android-ndk-version.txt'
    if not pin_file.is_file():
        fail(f"{pin_file} doesn't exist: WGF_HOME isn't a libwgf with Android")
    wanted = os.environ.get('LIBWGF_ANDROID_NDK_VERSION') or pin_file.read_text(encoding='utf-8').split()[0]
    if os.environ.get('ANDROID_NDK_ROOT'):
        path = Path(os.environ['ANDROID_NDK_ROOT'])
    elif sdk():
        path = sdk() / 'ndk' / wanted
    else:
        fail(f'requires the NDK {wanted}: set ANDROID_NDK_ROOT, or ANDROID_HOME to the SDK it is installed in')
    properties = path / 'source.properties'
    revision = ([line.split('=', 1)[1].strip() for line in properties.read_text(encoding='utf-8').splitlines()
                 if line.startswith('Pkg.Revision')] if properties.is_file() else [])
    if revision != [wanted]:
        fail(f"{path} isn't the NDK {wanted} (sdkmanager \"ndk;{wanted}\")")
    return path


def ndk_bin(root):
    host = {'Linux': 'linux-x86_64', 'Darwin': 'darwin-x86_64', 'Windows': 'windows-x86_64'}[platform.system()]
    return root / 'toolchains' / 'llvm' / 'prebuilt' / host / 'bin'


def user_cache():
    if platform.system() == 'Windows':
        base = Path(os.environ.get('LOCALAPPDATA', Path.home() / 'AppData' / 'Local'))
    elif platform.system() == 'Darwin':
        base = Path.home() / 'Library' / 'Caches'
    else:
        base = Path(os.environ.get('XDG_CACHE_HOME') or Path.home() / '.cache')
    return base / 'libwgf-beef'


def run(command, **kwargs):
    done = subprocess.run([str(part) for part in command], **kwargs)
    if done.returncode != 0:
        fail(f'{Path(str(command[0])).name} failed (exit {done.returncode})')
    return done


def beef_runtime(beef, ndk_root, variant):
    """Beef's runtime for Android, built from Beef's sources into the cache (cmake rebuilds what changed)."""
    source = (Path(beef) / '..' / '..' / 'BeefRT').resolve()
    if not (source / 'CMakeLists.txt').is_file():
        fail(f"{source} doesn't have Beef's runtime sources: BeefBuild must be one built from a Beef checkout")
    build_type = 'Debug' if variant == 'debug' else 'Release'
    build = user_cache() / 'android-arm64' / f'beefrt-{variant}'
    if not (build / 'CMakeCache.txt').is_file() or source.as_posix() not in (build / 'CMakeCache.txt').read_text(encoding='utf-8'):
        shutil.rmtree(build, ignore_errors=True)
        run(['cmake', '-S', source, '-B', build, '-G', 'Ninja',
             f'-DCMAKE_TOOLCHAIN_FILE={(ndk_root / "build" / "cmake" / "android.toolchain.cmake").as_posix()}',
             '-DANDROID_ABI=arm64-v8a', '-DANDROID_PLATFORM=26', '-DANDROID_STL=c++_static',
             f'-DCMAKE_BUILD_TYPE={build_type}', '-DBF_DISABLE_FFI=1'], stdout=subprocess.DEVNULL)
    run(['cmake', '--build', build], stdout=subprocess.DEVNULL)
    library = build / build_type / 'bin' / ('libBeefRT_d.a' if variant == 'debug' else 'libBeefRT.a')
    if not library.is_file():
        fail(f"Beef's runtime built, but {library} doesn't exist")
    return library


def link(opts):
    home = wgf_home()
    wgf_lib = home / 'lib' / 'android-arm64' / opts.variant / 'libwgf.a'
    if not wgf_lib.is_file():
        fail(f"WGF_HOME ({home}) doesn't have the android-arm64/{opts.variant} variant: {wgf_lib} doesn't exist.")
    build = Path(opts.build_dir)
    app = build / f'{opts.name}.a'
    if not app.is_file():
        fail(f"{app} doesn't exist: BeefBuild didn't write the application")
    root = ndk()
    tools = ndk_bin(root)
    clang = tools / ('clang.cmd' if platform.system() == 'Windows' else 'clang')
    clangxx = tools / ('clang++.cmd' if platform.system() == 'Windows' else 'clang++')
    runtime = beef_runtime(opts.beef, root, opts.variant)

    flags = ['-g', '-O0'] if opts.variant == 'debug' else ['-O2']
    objects = []
    for source in (WGF / 'android_main.c', WGF / 'wgf_inline.c'):
        obj = build / f'{source.stem}.o'
        run([clang, f'--target={TRIPLE}', '-std=c11', '-fPIC', '-ffp-contract=off', *flags,
             f'-I{home / "include"}', '-c', source, '-o', obj])
        objects.append(obj)

    # Segments aligned to 16 KB, so the library loads on a device with 16 KB pages (Android 15 on),
    # as libwgf's own Android builds are (ANDROID_SUPPORT_FLEXIBLE_PAGE_SIZES).
    out = build / f'lib{opts.name.lower()}.so'
    run([clangxx, f'--target={TRIPLE}', '-shared', '-o', out,
         '-Wl,-u,ANativeActivity_onCreate', '-Wl,--no-undefined', '-Wl,-z,max-page-size=16384', *(['-s'] if opts.variant == 'release' else []),
         *objects, '-Wl,--whole-archive', app, '-Wl,--no-whole-archive', wgf_lib, runtime,
         '-static-libstdc++', '-landroid', '-lEGL', '-lGLESv3', '-laaudio', '-llog', '-lm', '-ldl'])
    print(f'android.py: linked {out}')


def find_adb():
    if os.environ.get('ADB'):
        return os.environ['ADB']
    found = shutil.which('adb')
    if found:
        return found
    adb = sdk() / 'platform-tools' / ('adb.exe' if platform.system() == 'Windows' else 'adb') if sdk() else None
    if adb and adb.is_file():
        return str(adb)
    fail("adb wasn't found: set ADB, put it on PATH, or set ANDROID_HOME")


def pack_apk():
    home = wgf_home()
    for path in (home / 'tools' / 'pack_apk.py', home.parent / 'tools' / 'pack_apk.py'):
        if path.is_file():
            return path
    fail(f"libwgf's pack_apk.py wasn't found in {home / 'tools'} or {home.parent / 'tools'}")


def run_app(opts):
    folder = Path(opts.dir)
    libraries = sorted(folder.glob('lib*.so'))
    if len(libraries) != 1:
        fail(f"{folder} doesn't have one lib<name>.so (build an aarch64-none-linux-android26 configuration)")
    library = libraries[0]
    name = re.fullmatch(r'lib(.+)\.so', library.name).group(1)
    package = f'org.libwgf.beef.{name}'
    adb = find_adb()

    command = [sys.executable, pack_apk(), library, '--out', folder / f'{name}.apk', '--package', package,
               '--label', f'{name} (Beef)', '--orientation', 'landscape', '--install']
    if (folder / 'assets').is_dir():
        command += ['--assets', folder / 'assets']
    run(command)

    autopilot = None
    if opts.autopilot:
        target = f'files/{Path(opts.autopilot).name}'
        staged = f'/data/local/tmp/{package}.autopilot'
        run([adb, 'push', opts.autopilot, staged], capture_output=True)
        run([adb, 'shell', f"run-as {package} sh -c 'mkdir -p files && cp {staged} {target}'"])
        run([adb, 'shell', 'rm', staged])
        app_dir = run([adb, 'shell', f'run-as {package} pwd'], capture_output=True, text=True).stdout.strip()
        autopilot = f'{app_dir}/{target}'

    start = [adb, 'shell', 'am', 'start', '-S', '-n', f'{package}/android.app.NativeActivity']
    if autopilot:
        start += ['--es', 'autopilot', autopilot]
    if opts.size:
        start += ['--es', 'size', opts.size]
    run([adb, 'logcat', '-c'])
    run(start, stdout=subprocess.DEVNULL)
    print(f'android.py: started {package}; its log: adb logcat -s libwgf stdout')
    if not opts.autopilot:
        return 0

    result = None
    deadline = time.monotonic() + opts.timeout
    while result is None and time.monotonic() < deadline:
        time.sleep(2)
        log = run([adb, 'logcat', '-d', '-s', 'libwgf'], capture_output=True, text=True).stdout
        found = re.search(r'wgf_autopilot: (PASS|FAIL).*', log)
        result = found.group(0) if found else None
    run([adb, 'shell', f'run-as {package} rm -f {target}'])
    if result is None:
        print(f'android.py: no autopilot result within {opts.timeout} seconds')
        return 1
    print(f'android.py: {result}')
    return 0 if 'PASS' in result else 1


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest='command', required=True)
    p = commands.add_parser('link', help='link an application BeefBuild wrote as a static library')
    p.add_argument('--name', required=True, help='the project name (BeefBuild wrote NAME.a)')
    p.add_argument('--variant', required=True, choices=['debug', 'release'])
    p.add_argument('--build-dir', required=True, help="the project's $(BuildDir)")
    p.add_argument('--beef', required=True, help="BeefBuild's $(BeefPath)")
    p = commands.add_parser('run', help='pack, install, and start an application on the device')
    p.add_argument('dir', help='the folder link wrote lib<name>.so in, with the assets beside it')
    p.add_argument('--autopilot', help='an autopilot to run (a debug build only); exit 0 when it passes')
    p.add_argument('--size', help='a fixed drawing surface, WxH')
    p.add_argument('--timeout', type=float, default=300, help='seconds to wait for the autopilot (default 300)')
    opts = parser.parse_args()
    if opts.command == 'link':
        link(opts)
        return 0
    return run_app(opts)


if __name__ == '__main__':
    sys.exit(main())
