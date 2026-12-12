"""Subscription download + decoding."""

from __future__ import annotations

import base64
import ipaddress
import json
import re
import socket
from urllib.parse import urlparse

import httpx

from .parser import b64decode_loose

MAX_BYTES = 3 * 1024 * 1024
USER_AGENT = "v2rayN/6.45 (Nexa Analyzer)"


class SubscriptionError(RuntimeError):
    pass


def _assert_public_url(url: str) -> None:
    parsed = urlparse(url)
    if parsed.scheme not in {"http", "https"}:
        raise SubscriptionError("only http(s) subscription links are supported")
    host = parsed.hostname or ""
    if not host:
        raise SubscriptionError("subscription link has no host")
    try:
        infos = socket.getaddrinfo(host, None)
    except socket.gaierror as exc:
        raise SubscriptionError(f"cannot resolve '{host}'") from exc
    for info in infos:
        ip = ipaddress.ip_address(info[4][0])
        if ip.is_private or ip.is_loopback or ip.is_link_local or ip.is_reserved:
            raise SubscriptionError("subscription host resolves to a private address")


async def fetch_subscription(url: str) -> str:
    """Download a subscription body and return the decoded list of links."""
    _assert_public_url(url)
    headers = {
        "User-Agent": USER_AGENT,
        "Accept": "*/*",
        "Accept-Encoding": "gzip, deflate",
    }
    try:
        async with httpx.AsyncClient(timeout=20, follow_redirects=True, headers=headers) as client:
            resp = await client.get(url)
            resp.raise_for_status()
            body = resp.content
    except httpx.HTTPStatusError as exc:
        raise SubscriptionError(f"subscription returned HTTP {exc.response.status_code}") from exc
    except httpx.HTTPError as exc:
        raise SubscriptionError(f"could not download subscription: {exc.__class__.__name__}") from exc

    if len(body) > MAX_BYTES:
        raise SubscriptionError("subscription is larger than 3 MB")
    return decode_subscription(body, resp.headers.get("content-type", ""))


def decode_subscription(body: bytes, content_type: str = "") -> str:
    text = body.decode("utf-8", "ignore").strip()
    if not text:
        raise SubscriptionError("subscription is empty")

    if text.startswith("{"):
        try:
            payload = json.loads(text)
        except json.JSONDecodeError:
            payload = None
        if isinstance(payload, dict):
            for key in ("outbounds", "configs", "links", "servers"):
                if isinstance(payload.get(key), list):
                    return "\n".join(_stringify(item) for item in payload[key])
    if text.startswith("["):
        try:
            payload = json.loads(text)
        except json.JSONDecodeError:
            payload = None
        if isinstance(payload, list):
            return "\n".join(_stringify(item) for item in payload)

    if re.search(r"^(vmess|vless|trojan|ss|ssr|hysteria2?|hy2|tuic)://", text, re.IGNORECASE | re.MULTILINE):
        return text

    # most providers ship a base64 blob
    try:
        decoded = b64decode_loose(text).decode("utf-8", "ignore").strip()
    except Exception as exc:  # noqa: BLE001
        raise SubscriptionError("subscription format is not supported") from exc
    if not re.search(r"://", decoded):
        raise SubscriptionError("subscription format is not supported")
    return decoded


def _stringify(item: object) -> str:
    if isinstance(item, str):
        return item
    if isinstance(item, dict):
        for key in ("link", "url", "uri"):
            if isinstance(item.get(key), str):
                return item[key]  # type: ignore[index]
    return json.dumps(item, ensure_ascii=False)


__all__ = ["fetch_subscription", "decode_subscription", "SubscriptionError", "b64decode_loose", "base64"]
