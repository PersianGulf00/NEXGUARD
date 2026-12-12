"""IP geolocation, ASN lookup and CDN detection helpers (cached, best effort)."""

from __future__ import annotations

import asyncio
import ipaddress
import time
from typing import Any

import httpx

_IP_CACHE: dict[str, tuple[float, dict[str, Any]]] = {}
_CACHE_TTL = 6 * 60 * 60
_CF_RANGES: list[ipaddress._BaseNetwork] = []
_CF_LOADED_AT = 0.0
_CF_LOCK = asyncio.Lock()

# Cloudflare publishes these; embedded so CDN detection works offline too.
_FALLBACK_CF = [
    "173.245.48.0/20",
    "103.21.244.0/22",
    "103.22.200.0/22",
    "103.31.4.0/22",
    "141.101.64.0/18",
    "108.162.192.0/18",
    "190.93.240.0/20",
    "188.114.96.0/20",
    "197.234.240.0/22",
    "198.41.128.0/17",
    "162.158.0.0/15",
    "104.16.0.0/13",
    "104.24.0.0/14",
    "172.64.0.0/13",
    "131.0.72.0/22",
    "2400:cb00::/32",
    "2606:4700::/32",
    "2803:f800::/32",
    "2405:b500::/32",
    "2405:8100::/32",
    "2a06:98c0::/29",
    "2c0f:f248::/32",
]

_CDN_ASN_HINTS = {
    "cloudflare": "cloudflare",
    "fastly": "fastly",
    "akamai": "akamai",
    "amazon": "cloudfront",
    "arvancloud": "arvan",
    "gcore": "gcore",
    "bunny": "bunny",
    "ddos-guard": "ddos-guard",
    "ddosguard": "ddos-guard",
}


async def load_cloudflare_ranges() -> list[ipaddress._BaseNetwork]:
    global _CF_RANGES, _CF_LOADED_AT
    if _CF_RANGES and time.time() - _CF_LOADED_AT < 24 * 3600:
        return _CF_RANGES
    async with _CF_LOCK:
        if _CF_RANGES and time.time() - _CF_LOADED_AT < 24 * 3600:
            return _CF_RANGES
        ranges: list[str] = []
        try:
            async with httpx.AsyncClient(timeout=6) as client:
                for version in ("v4", "v6"):
                    resp = await client.get(f"https://www.cloudflare.com/ips-{version}")
                    if resp.status_code == 200:
                        ranges.extend(line.strip() for line in resp.text.splitlines() if line.strip())
        except httpx.HTTPError:
            ranges = []
        if not ranges:
            ranges = list(_FALLBACK_CF)
        parsed: list[ipaddress._BaseNetwork] = []
        for item in ranges:
            try:
                parsed.append(ipaddress.ip_network(item, strict=False))
            except ValueError:
                continue
        _CF_RANGES = parsed or [ipaddress.ip_network(i) for i in _FALLBACK_CF]
        _CF_LOADED_AT = time.time()
        return _CF_RANGES


async def is_cloudflare_ip(ip: str) -> bool:
    try:
        addr = ipaddress.ip_address(ip)
    except ValueError:
        return False
    for net in await load_cloudflare_ranges():
        if addr in net:
            return True
    return False


async def lookup_ip(ip: str) -> dict[str, Any]:
    """Country / city / ASN / ISP for an IP address."""
    if not ip:
        return {}
    cached = _IP_CACHE.get(ip)
    if cached and time.time() - cached[0] < _CACHE_TTL:
        return cached[1]

    result: dict[str, Any] = {}
    try:
        async with httpx.AsyncClient(timeout=6) as client:
            resp = await client.get(
                f"https://ipwho.is/{ip}",
                params={"fields": "success,country,country_code,city,connection,type"},
            )
            data = resp.json()
            if data.get("success"):
                connection = data.get("connection") or {}
                result = {
                    "country": data.get("country") or "",
                    "country_code": (data.get("country_code") or "").upper(),
                    "city": data.get("city") or "",
                    "isp": connection.get("isp") or connection.get("org") or "",
                    "asn": connection.get("asn") or "",
                    "domain": connection.get("domain") or "",
                    "ip_type": data.get("type") or "",
                }
    except (httpx.HTTPError, ValueError):
        result = {}

    if not result:
        try:
            async with httpx.AsyncClient(timeout=6) as client:
                resp = await client.get(
                    f"http://ip-api.com/json/{ip}",
                    params={"fields": "status,country,countryCode,city,isp,org,as"},
                )
                data = resp.json()
                if data.get("status") == "success":
                    result = {
                        "country": data.get("country") or "",
                        "country_code": (data.get("countryCode") or "").upper(),
                        "city": data.get("city") or "",
                        "isp": data.get("isp") or "",
                        "asn": (data.get("as") or "").split(" ")[0],
                        "domain": "",
                        "ip_type": "",
                    }
        except (httpx.HTTPError, ValueError):
            result = {}

    if not result:
        result = {"country": "", "country_code": "", "city": "", "isp": "", "asn": "", "domain": "", "ip_type": ""}

    _IP_CACHE[ip] = (time.time(), result)
    return result


def cdn_from_asn(asn: str, isp: str) -> str | None:
    haystack = f"{asn} {isp}".lower()
    for needle, label in _CDN_ASN_HINTS.items():
        if needle in haystack:
            return label
    return None
