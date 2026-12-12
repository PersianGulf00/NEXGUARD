"""sing-box process supervision: turn a parsed config into a local SOCKS5 proxy."""

from __future__ import annotations

import asyncio
import json
import os
import shutil
import socket
import tempfile
import time
from contextlib import asynccontextmanager
from pathlib import Path

from .parser import ParsedConfig

SINGBOX_BIN = os.environ.get("SINGBOX_BIN", "/usr/local/bin/sing-box")


class EngineError(RuntimeError):
    """The tunnel could not be established."""


class EngineUnavailable(EngineError):
    """sing-box is missing on this host."""


def binary_available() -> bool:
    return shutil.which(SINGBOX_BIN) is not None or Path(SINGBOX_BIN).exists()


def binary_version() -> str:
    if not binary_available():
        return "unavailable"
    try:
        import subprocess

        out = subprocess.run([SINGBOX_BIN, "version"], capture_output=True, text=True, timeout=5)
        first = (out.stdout or out.stderr or "").strip().splitlines()
        return first[0] if first else "unknown"
    except Exception:  # noqa: BLE001
        return "unknown"


def _free_port() -> int:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        sock.bind(("127.0.0.1", 0))
        return sock.getsockname()[1]


def build_config(outbound: dict, listen_port: int) -> dict:
    return {
        "log": {"level": "info", "timestamp": True},
        "inbounds": [
            {
                "type": "socks",
                "tag": "socks-in",
                "listen": "127.0.0.1",
                "listen_port": listen_port,
                "sniff": True,
                "sniff_override_destination": False,
            }
        ],
        "outbounds": [outbound, {"type": "direct", "tag": "direct"}],
        "route": {"final": "proxy", "auto_detect_interface": True},
        "experimental": {"cache_file": {"enabled": False}},
    }


async def _wait_for_port(port: int, proc: asyncio.subprocess.Process, timeout: float) -> None:
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if proc.returncode is not None:
            raise EngineError("tunnel exited during startup")
        try:
            reader, writer = await asyncio.open_connection("127.0.0.1", port)
            writer.close()
            with _suppress():
                await writer.wait_closed()
            return
        except OSError:
            await asyncio.sleep(0.12)
    raise EngineError("tunnel did not open a local port in time")


class _suppress:
    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return True


@asynccontextmanager
async def tunnel(cfg: ParsedConfig, startup_timeout: float = 12.0):
    """Start sing-box for `cfg` and yield the local SOCKS5 port."""
    if not binary_available():
        raise EngineUnavailable("sing-box binary is not installed")

    outbound = cfg.to_outbound()
    port = _free_port()
    tmpdir = Path(tempfile.mkdtemp(prefix="nexa-test-"))
    config_path = tmpdir / "config.json"
    config_path.write_text(json.dumps(build_config(outbound, port), indent=2), encoding="utf-8")

    proc = await asyncio.create_subprocess_exec(
        SINGBOX_BIN,
        "run",
        "-c",
        str(config_path),
        cwd=str(tmpdir),
        stdout=asyncio.subprocess.PIPE,
        stderr=asyncio.subprocess.STDOUT,
    )
    log_chunks: list[str] = []

    async def drain() -> None:
        assert proc.stdout is not None
        while True:
            line = await proc.stdout.readline()
            if not line:
                break
            log_chunks.append(line.decode("utf-8", "ignore"))
            if len(log_chunks) > 400:
                del log_chunks[:200]

    drainer = asyncio.create_task(drain())
    try:
        try:
            await _wait_for_port(port, proc, startup_timeout)
        except EngineError as exc:
            await asyncio.sleep(0.35)
            detail = "".join(log_chunks[-25:]).strip()
            raise EngineError(f"{exc}: {detail[-1200:]}" if detail else str(exc)) from exc

        yield port, log_chunks
    finally:
        if proc.returncode is None:
            proc.terminate()
            try:
                await asyncio.wait_for(proc.wait(), timeout=4)
            except asyncio.TimeoutError:
                proc.kill()
                await proc.wait()
        drainer.cancel()
        with _suppress():
            await drainer
        shutil.rmtree(tmpdir, ignore_errors=True)
