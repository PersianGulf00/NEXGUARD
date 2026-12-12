"""Network measurements: direct latency, TLS handshake, proxy round-trip, exit trace, throughput."""

from __future__ import annotations

import asyncio
import socket
import ssl
import statistics
import time
from typing import Any

import httpx

PROBE_URL = "https://cp.cloudflare.com/generate_204"
TRACE_URL = "https://www.cloudflare.com/cdn-cgi/trace"
SPEED_URL = "https://speed.cloudflare.com/__down?bytes={size}"


def _stats(samples: list[float], attempts: int) -> dict[str, Any]:
    if not samples:
        return {"samples": [], "avg": None, "min": None, "max": None, "jitter": None, "loss": 1.0}
    jitter = statistics.pstdev(samples) if len(samples) > 1 else 0.0
    return {
        "samples": [round(s, 1) for s in samples],
        "avg": round(statistics.fmean(samples), 1),
        "min": round(min(samples), 1),
        "max": round(max(samples), 1),
        "jitter": round(jitter, 1),
        "loss": round(max(0.0, 1 - len(samples) / max(attempts, 1)), 3),
    }


async def tcp_latency(host: str, port: int, samples: int = 4, timeout: float = 3.0) -> dict[str, Any]:
    timings: list[float] = []
    for _ in range(samples):
        started = time.perf_counter()
        writer = None
        try:
            _, writer = await asyncio.wait_for(asyncio.open_connection(host, port), timeout=timeout)
            timings.append((time.perf_counter() - started) * 1000)
        except (OSError, asyncio.TimeoutError):
            continue
        finally:
            if writer is not None:
                writer.close()
        await asyncio.sleep(0.05)
    return _stats(timings, samples)


def _tls_probe_blocking(host: str, port: int, server_name: str, timeout: float) -> dict[str, Any]:
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
    context.check_hostname = False
    context.verify_mode = ssl.CERT_NONE
    context.set_alpn_protocols(["h2", "http/1.1"])
    started = time.perf_counter()
    with socket.create_connection((host, port), timeout=timeout) as raw:
        with context.wrap_socket(raw, server_hostname=server_name or host) as tls:
            elapsed = (time.perf_counter() - started) * 1000
            cert = tls.getpeercert() or {}
            binary_cert = tls.getpeercert(binary_form=True)
            issuer = _cert_field(cert, "issuer")
            subject = _cert_field(cert, "subject")
            not_after = cert.get("notAfter", "")
            days_left = _days_until(not_after)
            return {
                "ok": True,
                "handshake_ms": round(elapsed, 1),
                "version": tls.version() or "",
                "cipher": (tls.cipher() or [""])[0],
                "alpn": tls.selected_alpn_protocol() or "",
                "issuer": issuer,
                "subject": subject,
                "not_after": not_after,
                "days_left": days_left,
                "cert_bytes": len(binary_cert or b""),
            }


def _cert_field(cert: dict, key: str) -> str:
    parts: list[str] = []
    for rdn in cert.get(key, []):  # type: ignore[union-attr]
        for item in rdn:
            if isinstance(item, (tuple, list)) and len(item) == 2:
                parts.append(f"{item[0]}={item[1]}")
    return ", ".join(parts)[:200]


def _days_until(stamp: str) -> int | None:
    if not stamp:
        return None
    try:
        parsed = time.strptime(stamp, "%b %d %H:%M:%S %Y %Z")
        return max(0, int((time.mktime(parsed) - time.time()) / 86400))
    except ValueError:
        return None


async def tls_handshake(host: str, port: int, server_name: str = "", timeout: float = 5.0) -> dict[str, Any]:
    loop = asyncio.get_running_loop()
    try:
        return await asyncio.wait_for(
            loop.run_in_executor(None, _tls_probe_blocking, host, port, server_name, timeout),
            timeout=timeout + 1,
        )
    except (OSError, ssl.SSLError, asyncio.TimeoutError) as exc:
        return {"ok": False, "error": exc.__class__.__name__}


async def proxy_roundtrip(socks_port: int, samples: int = 3, timeout: float = 10.0) -> dict[str, Any]:
    """Real round-trip time through the tunnel (measures actual usability)."""
    timings: list[float] = []
    errors: list[str] = []
    url = f"socks5://127.0.0.1:{socks_port}"
    for _ in range(samples):
        started = time.perf_counter()
        try:
            async with httpx.AsyncClient(proxy=url, timeout=timeout, verify=False, trust_env=False) as client:
                resp = await client.get(PROBE_URL)
                if resp.status_code >= 400:
                    raise httpx.HTTPError(f"HTTP {resp.status_code}")
            timings.append((time.perf_counter() - started) * 1000)
        except Exception as exc:  # noqa: BLE001
            errors.append(exc.__class__.__name__)
        await asyncio.sleep(0.05)
    stats = _stats(timings, samples)
    if errors:
        stats["errors"] = sorted(set(errors))[:3]
    return stats


async def exit_trace(socks_port: int, timeout: float = 12.0) -> dict[str, Any]:
    """Where the traffic actually exits (IP, country, Cloudflare colo, WARP)."""
    url = f"socks5://127.0.0.1:{socks_port}"
    try:
        async with httpx.AsyncClient(proxy=url, timeout=timeout, verify=False, trust_env=False) as client:
            resp = await client.get(TRACE_URL)
            resp.raise_for_status()
    except Exception as exc:  # noqa: BLE001
        return {"ok": False, "error": exc.__class__.__name__}
    data: dict[str, str] = {}
    for line in resp.text.splitlines():
        if "=" in line:
            key, _, value = line.partition("=")
            data[key.strip()] = value.strip()
    return {
        "ok": True,
        "ip": data.get("ip", ""),
        "loc": data.get("loc", ""),
        "colo": data.get("colo", ""),
        "warp": data.get("warp", ""),
        "tls": data.get("tls", ""),
        "http": data.get("http", ""),
    }


async def download_speed(socks_port: int, size_bytes: int = 10_000_000, timeout: float = 60.0) -> dict[str, Any]:
    """Throughput measured from inside the tunnel."""
    url = f"socks5://127.0.0.1:{socks_port}"
    payload = SPEED_URL.format(size=size_bytes)
    started = time.perf_counter()
    received = 0
    first_byte_at: float | None = None
    try:
        async with httpx.AsyncClient(proxy=url, timeout=timeout, verify=False, trust_env=False) as client:
            async with client.stream("GET", payload) as resp:
                resp.raise_for_status()
                async for chunk in resp.aiter_raw():
                    if first_byte_at is None:
                        first_byte_at = time.perf_counter()
                    received += len(chunk)
                    if time.perf_counter() - started > timeout:
                        break
    except Exception as exc:  # noqa: BLE001
        return {"ok": False, "error": exc.__class__.__name__, "mbps": None, "bytes": received}

    elapsed = max(time.perf_counter() - (first_byte_at or started), 0.001)
    mbps = (received * 8) / elapsed / 1_000_000
    return {
        "ok": received > 0,
        "mbps": round(mbps, 2) if received >= 50_000 else None,
        "bytes": received,
        "seconds": round(elapsed, 3),
        "ttfb_ms": round(((first_byte_at or started) - started) * 1000, 1),
    }


async def resolve_host(host: str, timeout: float = 4.0) -> dict[str, Any]:
    loop = asyncio.get_running_loop()
    started = time.perf_counter()
    try:
        infos = await asyncio.wait_for(
            loop.run_in_executor(None, socket.getaddrinfo, host, None, 0, socket.SOCK_STREAM),
            timeout=timeout,
        )
    except (socket.gaierror, asyncio.TimeoutError):
        return {"ok": False, "ips": [], "ms": None}
    ips: list[str] = []
    for info in infos:
        ip = info[4][0]
        if ip not in ips:
            ips.append(ip)
    return {"ok": bool(ips), "ips": ips[:5], "ms": round((time.perf_counter() - started) * 1000, 1)}
