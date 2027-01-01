#!/usr/bin/env python3
"""Run task 8's separate Godot host/guest processes on loopback (no external service)."""

import argparse
import os
from pathlib import Path
import queue
import socket
import subprocess
import tempfile
import threading
import time

ROOT = Path(__file__).resolve().parents[1]
TIMEOUT = 18


class Role:
    def __init__(self, godot: str, name: str, port: int, flags: Path) -> None:
        self.name = name
        self.events: queue.Queue[str] = queue.Queue()
        self.lines: list[str] = []
        self.process = subprocess.Popen(
            [godot, "--headless", "--max-fps", "120", "--path", str(ROOT),
             "--script", "res://tests/network_test.gd", "--", name,
             str(port), str(flags)],
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
            encoding="utf-8", errors="replace", bufsize=1,
        )
        self.reader = threading.Thread(target=self._read, daemon=True)
        self.reader.start()

    def _read(self) -> None:
        assert self.process.stdout is not None
        for line in self.process.stdout:
            line = line.rstrip()
            self.lines.append(line)
            print(f"[{self.name}] {line}", flush=True)
            self.events.put(line)

    def wait_marker(self, marker: str) -> None:
        deadline = time.monotonic() + TIMEOUT
        while time.monotonic() < deadline:
            try:
                line = self.events.get(timeout=min(0.25, max(0.01, deadline - time.monotonic())))
            except queue.Empty:
                if self.process.poll() is not None and not self.reader.is_alive():
                    break
                continue
            if line == marker:
                return
        raise RuntimeError(f"{self.name} did not reach {marker}")

    def wait_success(self) -> None:
        status = self.process.wait(timeout=TIMEOUT)
        self.reader.join(timeout=2)
        if status != 0 or any(line.startswith(("FAIL ", "SCRIPT ERROR:", "ERROR:")) for line in self.lines):
            raise RuntimeError(f"{self.name} failed (exit {status})")

    def stop(self) -> None:
        if self.process.poll() is None:
            self.process.terminate()
            try:
                self.process.wait(timeout=3)
            except subprocess.TimeoutExpired:
                self.process.kill()
                self.process.wait(timeout=3)
        self.reader.join(timeout=2)


def free_port() -> int:
    # An ephemeral port avoids conflicts with a normal Dragonfall host.
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
        sock.bind(("127.0.0.1", 0))
        return int(sock.getsockname()[1])


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    args = parser.parse_args()
    roles: list[Role] = []
    with tempfile.TemporaryDirectory(prefix="dragonfall-net-") as tmp:
        flags = Path(tmp)
        port = free_port()

        def start(name: str, use_port: int = port) -> Role:
            role = Role(args.godot, name, use_port, flags)
            roles.append(role)
            return role

        try:
            host = start("host")
            host.wait_marker("HOST_LISTENING")
            guest = start("guest")
            host.wait_marker("HOST_BOTH_READY")
            guest.wait_marker("GUEST_BOTH_READY")
            overflow = start("overflow")
            overflow.wait_success()
            (flags / "capacity_checked").touch()
            host.wait_marker("HOST_CAPACITY_OK")
            (flags / "release_guest").touch()
            guest.wait_success()
            host.wait_marker("HOST_GUEST_LEFT")
            rejoin = start("rejoin")
            host.wait_marker("HOST_REJOIN_READY")
            rejoin.wait_marker("REJOIN_BOTH_READY")
            (flags / "stop_host").touch()
            host.wait_success()
            rejoin.wait_success()
            absent = start("absent", free_port())
            absent.wait_success()
            print("NETWORK TESTS PASSED", flush=True)
            return 0
        except (OSError, RuntimeError, subprocess.TimeoutExpired) as exc:
            print(f"NETWORK TESTS FAILED: {exc}", flush=True)
            return 1
        finally:
            for role in reversed(roles):
                role.stop()


if __name__ == "__main__":
    raise SystemExit(main())
