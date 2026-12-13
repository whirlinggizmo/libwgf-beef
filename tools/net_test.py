#!/usr/bin/env python3
"""The binding's network check: binding/test's Headless build against libwgf's test server.

    WGF_HOME=... tools/net_test.py [--build]

It starts $WGF_HOME/bin/linux-x64/wgf-echo on a free port (TCP for its WebSocket, UDP of the same
number for WebTransport) with its test certificate (WGF_ECHO_CERT and WGF_ECHO_KEY unset), reads
the certificate's SHA-256 it prints, and runs binding/test's Headless build (built first with
--build) with `--echo PORT HASH`: binding/test's checks, then a WebSocket and a WebTransport
session to the server, each echoed and ended by its "close" (src/Net.bf). Exits as the test does:
0 when it prints PASS. libwgf's docs/BINDINGS.md points a binding's network tests at wgf-echo; its
docs/BUILDING.md, "The test server", says what it does. Linux only. Standard library only.
"""
import argparse
import os
import re
import socket
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TEST = ROOT / 'binding' / 'test'


def free_port():
    """A port free on TCP and on UDP alike."""
    for _ in range(50):
        with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as tcp:
            tcp.bind(('127.0.0.1', 0))
            port = tcp.getsockname()[1]
            try:
                with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as udp:
                    udp.bind(('0.0.0.0', port))
                return port
            except OSError:
                continue
    sys.exit('net_test: no port free on both TCP and UDP')


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--build', action='store_true', help="build binding/test's Headless configuration first")
    args = parser.parse_args()
    home = os.environ.get('WGF_HOME')
    if not home:
        sys.exit('net_test: WGF_HOME is not set')
    echo = Path(home) / 'bin' / 'linux-x64' / 'wgf-echo'
    if not echo.exists():
        sys.exit(f'net_test: {echo} is not there (a libwgf before its test server)')
    if args.build and subprocess.run(['BeefBuild', '-config=Headless'], cwd=TEST).returncode != 0:
        return 1
    test = TEST / 'build' / 'Headless_Linux64' / 'WgfTest' / 'WgfTest'
    if not test.exists():
        sys.exit(f'net_test: {test} is not there (build binding/test with -config=Headless, or pass --build)')

    port = free_port()
    env = {k: v for k, v in os.environ.items() if k not in ('WGF_ECHO_CERT', 'WGF_ECHO_KEY')}
    server = subprocess.Popen([str(echo), '--stdin', '--port', str(port)], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, env=env, text=True)
    try:
        hash_ = None
        for line in server.stdout:
            print(line.rstrip())
            match = re.search(r'SHA-256 ([0-9A-Fa-f:]+)', line)
            if match:
                hash_ = match.group(1)
                break
        if not hash_:
            print('net_test: wgf-echo printed no certificate hash', file=sys.stderr)
            return 1
        return subprocess.run([str(test), '--echo', str(port), hash_], cwd=test.parent).returncode
    finally:
        server.stdin.close()  # --stdin: it stops when its standard input ends
        try:
            server.wait(timeout=10)
        except subprocess.TimeoutExpired:
            server.kill()


if __name__ == '__main__':
    sys.exit(main())
