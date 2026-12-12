"""URL / payload parsing for proxy share links (vmess, vless, trojan, ss, hysteria2, tuic)."""

from __future__ import annotations

import base64
import binascii
import json
import re
from dataclasses import dataclass, field
from typing import Any
from urllib.parse import parse_qs, unquote, urlparse


class ParseError(ValueError):
    """Raised when a share link cannot be understood."""


def b64decode_loose(value: str) -> bytes:
    """Decode base64 that may be URL-safe and/or unpadded."""
    cleaned = value.strip().replace("\n", "").replace("\r", "").replace(" ", "+")
    cleaned = cleaned.replace("-", "+").replace("_", "/")
    cleaned += "=" * ((-len(cleaned)) % 4)
    return base64.b64decode(cleaned, validate=False)


def _truthy(value: Any) -> bool:
    if isinstance(value, bool):
        return value
    if value is None:
        return False
    return str(value).strip().lower() in {"1", "true", "yes", "on", "tls", "reality"}


def _int(value: Any, default: int = 0) -> int:
    try:
        return int(str(value).strip())
    except (TypeError, ValueError):
        return default


def _split_hostport(hostport: str) -> tuple[str, int]:
    hostport = hostport.strip()
    if hostport.startswith("["):  # ipv6 literal
        host, _, rest = hostport[1:].partition("]")
        port = rest.lstrip(":")
    else:
        host, _, port = hostport.rpartition(":")
    if not host:
        raise ParseError("missing host")
    return host, _int(port, 443)


def _clean_list(value: str | None) -> list[str]:
    if not value:
        return []
    return [item for item in re.split(r"[,\s]+", unquote(value)) if item]


@dataclass
class ParsedConfig:
    raw: str
    protocol: str = ""
    name: str = ""
    server: str = ""
    port: int = 0
    network: str = "tcp"
    security: str = "none"
    sni: str = ""
    host_header: str = ""
    path: str = ""
    service_name: str = ""
    uuid: str = ""
    password: str = ""
    method: str = ""
    flow: str = ""
    fingerprint: str = ""
    public_key: str = ""
    short_id: str = ""
    spider_x: str = ""
    alpn: list[str] = field(default_factory=list)
    allow_insecure: bool = False
    plugin: str = ""
    plugin_opts: str = ""
    obfs: str = ""
    obfs_password: str = ""
    congestion_control: str = ""
    udp_relay_mode: str = ""
    alter_id: int = 0
    extra: dict[str, Any] = field(default_factory=dict)
    warnings: list[str] = field(default_factory=list)

    # ---------------------------------------------------------------- helpers
    @property
    def tls_enabled(self) -> bool:
        return self.security in {"tls", "reality", "xtls"}

    @property
    def display_name(self) -> str:
        if self.name:
            return self.name
        return f"{self.server}:{self.port}"

    @property
    def fingerprint_host(self) -> str:
        """Host we should resolve / probe on the wire (CDN-friendly)."""
        return self.host_header or self.sni or self.server

    def tls_block(self) -> dict[str, Any] | None:
        if not self.tls_enabled:
            return None
        tls: dict[str, Any] = {"enabled": True}
        server_name = self.sni or self.host_header
        if server_name and not _is_ip(server_name):
            tls["server_name"] = server_name
        if self.allow_insecure:
            tls["insecure"] = True
        if self.alpn:
            tls["alpn"] = self.alpn
        if self.security == "reality":
            reality: dict[str, Any] = {"enabled": True}
            if self.public_key:
                reality["public_key"] = self.public_key
            if self.short_id:
                reality["short_id"] = self.short_id
            tls["reality"] = reality
        if self.fingerprint:
            tls["utls"] = {"enabled": True, "fingerprint": self.fingerprint}
        return tls

    def transport_block(self) -> dict[str, Any] | None:
        net = (self.network or "tcp").lower()
        if net in {"tcp", "raw", ""}:
            return None
        if net in {"ws", "websocket"}:
            transport: dict[str, Any] = {"type": "ws", "path": self.path or "/"}
            if self.host_header:
                transport["headers"] = {"Host": self.host_header}
            if self.extra.get("ed"):
                transport["max_early_data"] = _int(self.extra.get("ed"), 2048)
                transport["early_data_header_name"] = self.extra.get("eh") or "Sec-WebSocket-Protocol"
            return transport
        if net == "grpc":
            return {"type": "grpc", "service_name": self.service_name or self.path or ""}
        if net in {"httpupgrade", "xhttp", "splithttp"}:
            block: dict[str, Any] = {"type": "httpupgrade", "path": self.path or "/"}
            if self.host_header:
                block["host"] = self.host_header
            return block
        if net in {"h2", "http"}:
            block = {"type": "http", "path": self.path or "/"}
            if self.host_header:
                block["host"] = [self.host_header]
            return block
        self.warnings.append(f"unsupported transport '{net}', falling back to raw tcp")
        return None

    # -------------------------------------------------------------- outbound
    def to_outbound(self) -> dict[str, Any]:
        """Build a sing-box outbound object for this configuration."""
        proto = self.protocol.lower()
        base: dict[str, Any] = {
            "type": "",
            "tag": "proxy",
            "server": self.server,
            "server_port": self.port,
        }

        if proto == "vmess":
            base.update(
                {
                    "type": "vmess",
                    "uuid": self.uuid,
                    "security": self.extra.get("scy") or "auto",
                    "alter_id": self.alter_id,
                }
            )
        elif proto == "vless":
            base.update({"type": "vless", "uuid": self.uuid})
            if self.flow:
                base["flow"] = self.flow
        elif proto == "trojan":
            base.update({"type": "trojan", "password": self.password})
        elif proto == "ss":
            base.update({"type": "shadowsocks", "method": self.method, "password": self.password})
            if self.plugin:
                base["plugin"] = self.plugin
                if self.plugin_opts:
                    base["plugin_opts"] = self.plugin_opts
        elif proto == "hysteria2":
            base.update({"type": "hysteria2", "password": self.password})
            if self.obfs_password:
                base["obfs"] = {"type": self.obfs or "salamander", "password": self.obfs_password}
        elif proto == "tuic":
            base.update(
                {
                    "type": "tuic",
                    "uuid": self.uuid,
                    "password": self.password,
                    "congestion_control": self.congestion_control or "bbr",
                    "udp_relay_mode": self.udp_relay_mode or "native",
                }
            )
        else:  # pragma: no cover - guarded earlier
            raise ParseError(f"unsupported protocol '{self.protocol}'")

        tls = self.tls_block()
        if tls:
            base["tls"] = tls
        transport = self.transport_block()
        if transport:
            base["transport"] = transport
        return base

    def summary(self) -> dict[str, Any]:
        return {
            "name": self.display_name,
            "protocol": self.protocol,
            "server": self.server,
            "port": self.port,
            "network": self.network or "tcp",
            "security": self.security,
            "sni": self.sni or self.host_header or self.server,
            "tls": self.tls_enabled,
            "path": self.path,
            "host": self.host_header,
            "service_name": self.service_name,
            "flow": self.flow,
            "fingerprint": self.fingerprint,
            "alpn": self.alpn,
            "warnings": self.warnings,
        }


def _is_ip(value: str) -> bool:
    return bool(re.fullmatch(r"[\d.]+", value or "")) or ":" in (value or "")


# --------------------------------------------------------------------- vmess
def parse_vmess(raw: str) -> ParsedConfig:
    body = raw[len("vmess://") :].split("#", 1)[0].strip()
    try:
        data = json.loads(b64decode_loose(body).decode("utf-8", "ignore"))
    except (binascii.Error, json.JSONDecodeError, UnicodeDecodeError) as exc:
        raise ParseError("invalid vmess payload") from exc
    server, port = str(data.get("add", "")).strip(), _int(data.get("port"))
    if not server or not port:
        raise ParseError("vmess link is missing server/port")

    cfg = ParsedConfig(
        raw=raw,
        protocol="vmess",
        name=str(data.get("ps") or data.get("remarks") or "").strip(),
        server=server,
        port=port,
        uuid=str(data.get("id", "")).strip(),
        alter_id=_int(data.get("aid")),
        network=(data.get("net") or "tcp").lower(),
        security="tls" if _truthy(data.get("tls")) else "none",
        sni=str(data.get("sni") or "").strip(),
        host_header=str(data.get("host") or "").strip(),
        path=str(data.get("path") or "").strip(),
        fingerprint=str(data.get("fp") or "").strip(),
        alpn=_clean_list(str(data.get("alpn") or "")),
    )
    cfg.extra.update({"scy": data.get("scy") or "auto"})
    if not cfg.uuid:
        raise ParseError("vmess link has no uuid")
    return cfg


# -------------------------------------------------------------- uri schemes
def _parse_uri(raw: str, protocol: str) -> ParsedConfig:
    parsed = urlparse(raw)
    fragment = unquote(parsed.fragment or "")
    query = parse_qs(parsed.query, keep_blank_values=True)

    def q(key: str, default: str = "") -> str:
        return (query.get(key) or [default])[0]

    userinfo = parsed.username or ""
    password = parsed.password or ""
    if protocol == "trojan":
        password = userinfo
        userinfo = ""
    elif protocol in {"vless"}:
        pass
    elif protocol == "tuic":
        password = password or ""
    if not parsed.hostname:
        raise ParseError(f"{protocol} link has no host")
    try:
        port = parsed.port or 443
    except ValueError as exc:  # pragma: no cover
        raise ParseError("invalid port") from exc

    network = (q("type") or q("network") or "tcp").lower()
    security = (q("security") or ("tls" if protocol in {"trojan", "hysteria2", "tuic"} else "none")).lower()
    insecure = _truthy(q("insecure")) or _truthy(q("allowInsecure")) or _truthy(q("allow_insecure"))

    cfg = ParsedConfig(
        raw=raw,
        protocol=protocol,
        name=fragment,
        server=parsed.hostname,
        port=port,
        network=network,
        security="none" if security in {"", "none"} else security,
        sni=q("sni") or q("peer") or q("host"),
        host_header=q("host"),
        path=unquote(q("path")) or "",
        service_name=q("serviceName") or q("service_name"),
        uuid=userinfo,
        password=password,
        flow=q("flow"),
        fingerprint=q("fp") or q("fingerprint"),
        public_key=q("pbk") or q("publicKey"),
        short_id=q("sid") or q("shortId"),
        spider_x=q("spx") or q("spiderX"),
        alpn=_clean_list(q("alpn")),
        allow_insecure=insecure,
        obfs=q("obfs"),
        obfs_password=q("obfs-password") or q("obfs_password"),
        congestion_control=q("congestion_control"),
        udp_relay_mode=q("udp_relay_mode"),
    )
    if protocol == "hysteria2" and not cfg.alpn:
        cfg.alpn = ["h3"]
    if protocol == "tuic":
        cfg.alpn = cfg.alpn or ["h3"]
        if not cfg.password and ":" in userinfo:
            cfg.uuid, _, cfg.password = userinfo.partition(":")
    cfg.extra.update({"ed": q("ed"), "eh": q("eh")})
    return cfg


# ------------------------------------------------------------------------ ss
def parse_ss(raw: str) -> ParsedConfig:
    body = raw[len("ss://") :]
    name = ""
    if "#" in body:
        body, name = body.split("#", 1)
        name = unquote(name)
    body = body.split("?", 1)[0]
    query = parse_qs(urlparse(raw).query, keep_blank_values=True)
    plugin = (query.get("plugin") or [""])[0]

    if "@" in body:
        userinfo, _, hostport = body.rpartition("@")
        try:
            decoded = b64decode_loose(unquote(userinfo)).decode("utf-8", "ignore")
        except binascii.Error:
            decoded = unquote(userinfo)
        method, _, password = decoded.partition(":")
    else:
        decoded = b64decode_loose(unquote(body)).decode("utf-8", "ignore")
        creds, _, hostport = decoded.rpartition("@")
        method, _, password = creds.partition(":")
    host, port = _split_hostport(hostport)
    if not method or not password:
        raise ParseError("shadowsocks link is missing credentials")

    cfg = ParsedConfig(
        raw=raw,
        protocol="ss",
        name=name,
        server=host,
        port=port,
        method=method.lower(),
        password=password,
        security="none",
    )
    if plugin:
        parts = plugin.split(";")
        cfg.plugin = parts[0]
        opts = []
        for item in parts[1:]:
            if not item:
                continue
            key, _, value = item.partition("=")
            if key == "host":
                cfg.host_header = value
            elif key == "path":
                cfg.path = value
            opts.append(item)
        cfg.plugin_opts = ";".join(opts)
        cfg.network = "ws" if cfg.plugin == "v2ray-plugin" else "tcp"
    return cfg


# --------------------------------------------------------------- dispatcher
def parse_link(raw: str) -> ParsedConfig:
    raw = raw.strip()
    if not raw:
        raise ParseError("empty line")
    lower = raw.lower()
    if lower.startswith("vmess://"):
        return parse_vmess(raw)
    if lower.startswith(("vless://",)):
        cfg = _parse_uri(raw, "vless")
        if not cfg.uuid:
            raise ParseError("vless link has no uuid")
        return cfg
    if lower.startswith("trojan://"):
        cfg = _parse_uri(raw, "trojan")
        # trojan urls keep the password in the userinfo position
        cfg.password = cfg.password or cfg.uuid
        cfg.uuid = ""
        if not cfg.password:
            raise ParseError("trojan link has no password")
        return cfg
    if lower.startswith("ss://"):
        return parse_ss(raw)
    if lower.startswith(("hysteria2://", "hy2://")):
        raw_fixed = raw.replace("hy2://", "hysteria2://", 1)
        cfg = _parse_uri(raw_fixed, "hysteria2")
        cfg.password = cfg.password or cfg.uuid
        cfg.uuid = ""
        if not cfg.password:
            raise ParseError("hysteria2 link has no password")
        return cfg
    if lower.startswith("tuic://"):
        cfg = _parse_uri(raw, "tuic")
        if not cfg.uuid:
            raise ParseError("tuic link has no uuid")
        return cfg
    raise ParseError("unsupported protocol")


def parse_many(text: str) -> tuple[list[ParsedConfig], list[dict[str, str]]]:
    """Parse a blob of links, returning configs plus per-line errors."""
    configs: list[ParsedConfig] = []
    errors: list[dict[str, str]] = []
    seen: set[str] = set()
    for line in re.split(r"[\r\n]+", text or ""):
        line = line.strip()
        if not line or line.startswith("#") or line.startswith("//"):
            continue
        try:
            cfg = parse_link(line)
        except ParseError as exc:
            errors.append({"line": line[:180], "error": str(exc)})
            continue
        key = f"{cfg.protocol}|{cfg.server}|{cfg.port}|{cfg.uuid or cfg.password}"
        if key in seen:
            continue
        seen.add(key)
        configs.append(cfg)
    return configs, errors
