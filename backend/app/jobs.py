"""Analysis jobs: orchestration, scoring and in-memory result storage."""

from __future__ import annotations

import asyncio
import math
import time
import uuid
from dataclasses import dataclass, field
from typing import Any

from . import engine, geo, measurer
from .parser import ParsedConfig

JOB_TTL = 45 * 60
MAX_JOBS = 200


def _clamp(value: float, low: float = 0.0, high: float = 1.0) -> float:
    return max(low, min(high, value))


def score_result(result: dict[str, Any]) -> tuple[int, str]:
    if not result.get("connected"):
        return 0, "unreachable"

    latency = (result.get("proxy") or {}).get("avg")
    speed = (result.get("speed") or {}).get("mbps")
    jitter = (result.get("proxy") or {}).get("jitter") or 0
    loss = (result.get("proxy") or {}).get("loss") or 0

    if latency is None:
        latency_score = 0.0
    else:
        latency_score = _clamp(1 - (latency - 100) / 1000)

    if speed is None:
        speed_score = 0.45 if result.get("speed", {}).get("ok") is False else 0.0
    else:
        speed_score = _clamp(math.sqrt(speed / 150))

    stability = _clamp((1 - loss) * (1 - min(jitter, 400) / 400))
    tls = result.get("tls") or {}
    if not tls.get("enabled"):
        tls_score = 0.7
    else:
        tls_score = 1.0 if tls.get("ok") and (tls.get("days_left") or 0) > 7 else 0.35
    exit_score = 1.0 if (result.get("exit") or {}).get("ok") else 0.3

    raw = (
        0.32 * latency_score
        + 0.26 * speed_score
        + 0.18 * stability
        + 0.14 * tls_score
        + 0.10 * exit_score
    )
    score = int(round(raw * 100))
    if score >= 90:
        grade = "S"
    elif score >= 78:
        grade = "A"
    elif score >= 62:
        grade = "B"
    elif score >= 45:
        grade = "C"
    else:
        grade = "D"
    return score, grade


@dataclass
class JobItem:
    index: int
    config: ParsedConfig
    status: str = "queued"
    result: dict[str, Any] = field(default_factory=dict)

    def to_dict(self) -> dict[str, Any]:
        return {
            "index": self.index,
            "status": self.status,
            "summary": self.config.summary(),
            "result": self.result,
        }


@dataclass
class Job:
    id: str
    options: dict[str, Any]
    items: list[JobItem]
    parse_errors: list[dict[str, str]] = field(default_factory=list)
    status: str = "queued"
    created_at: float = field(default_factory=time.time)
    finished_at: float | None = None
    error: str | None = None

    @property
    def done_count(self) -> int:
        return sum(1 for item in self.items if item.status in {"done", "failed"})

    def to_dict(self) -> dict[str, Any]:
        finished = [item for item in self.items if item.result]
        ranked = sorted(finished, key=lambda item: item.result.get("score", 0), reverse=True)
        return {
            "id": self.id,
            "status": self.status,
            "error": self.error,
            "options": self.options,
            "total": len(self.items),
            "done": self.done_count,
            "elapsed": round((self.finished_at or time.time()) - self.created_at, 1),
            "parse_errors": self.parse_errors,
            "items": [item.to_dict() for item in self.items],
            "ranking": [item.index for item in ranked],
            "best": ranked[0].index if ranked else None,
        }


_JOBS: dict[str, Job] = {}
_TASKS: dict[str, asyncio.Task] = {}


def _gc() -> None:
    now = time.time()
    stale = [jid for jid, job in _JOBS.items() if now - (job.finished_at or job.created_at) > JOB_TTL]
    for jid in stale:
        _JOBS.pop(jid, None)
        _TASKS.pop(jid, None)
    if len(_JOBS) > MAX_JOBS:
        for jid in sorted(_JOBS, key=lambda key: _JOBS[key].created_at)[: len(_JOBS) - MAX_JOBS]:
            _JOBS.pop(jid, None)


def get_job(job_id: str) -> Job | None:
    return _JOBS.get(job_id)


def create_job(
    configs: list[ParsedConfig],
    parse_errors: list[dict[str, str]],
    options: dict[str, Any],
) -> Job:
    _gc()
    job = Job(
        id=uuid.uuid4().hex[:12],
        options=options,
        items=[JobItem(index=i, config=cfg) for i, cfg in enumerate(configs)],
        parse_errors=parse_errors,
    )
    _JOBS[job.id] = job
    _TASKS[job.id] = asyncio.create_task(_run(job))
    return job


async def _run(job: Job) -> None:
    job.status = "running"
    semaphore = asyncio.Semaphore(int(job.options.get("concurrency", 3)))

    async def worker(item: JobItem) -> None:
        async with semaphore:
            item.status = "running"
            try:
                item.result = await analyze(item.config, job.options)
                item.status = "done"
            except Exception as exc:  # noqa: BLE001
                item.status = "failed"
                item.result = {
                    "connected": False,
                    "error": str(exc)[:400] or exc.__class__.__name__,
                    "score": 0,
                    "grade": "D",
                }
            job.status = "running" if job.done_count < len(job.items) else "done"

    try:
        await asyncio.gather(*(worker(item) for item in job.items))
    except Exception as exc:  # noqa: BLE001
        job.error = str(exc)[:300]
    job.status = "done" if not job.error else "failed"
    job.finished_at = time.time()


async def analyze(cfg: ParsedConfig, options: dict[str, Any]) -> dict[str, Any]:
    """Full pipeline for a single configuration."""
    result: dict[str, Any] = {
        "connected": False,
        "score": 0,
        "grade": "D",
        "server": cfg.server,
        "port": cfg.port,
    }

    probe_host = cfg.fingerprint_host
    resolved = await measurer.resolve_host(probe_host)
    result["dns"] = resolved

    entry_ip = resolved["ips"][0] if resolved.get("ips") else ""
    entry_geo, cf_entry = await asyncio.gather(
        geo.lookup_ip(entry_ip) if entry_ip else asyncio.sleep(0),
        geo.is_cloudflare_ip(entry_ip) if entry_ip else asyncio.sleep(0),
    )
    if entry_ip:
        result["entry"] = {
            "ip": entry_ip,
            **entry_geo,  # type: ignore[dict-item]
            "cdn": "cloudflare" if cf_entry else geo.cdn_from_asn(entry_geo.get("asn", ""), entry_geo.get("isp", "")),
        }
        result["tcp"] = await measurer.tcp_latency(entry_ip, cfg.port, samples=int(options.get("ping_samples", 4)))

    tls_info: dict[str, Any] = {"enabled": cfg.tls_enabled}
    if cfg.tls_enabled:
        tls_info.update(
            await measurer.tls_handshake(entry_ip or probe_host, cfg.port, cfg.sni or cfg.host_header or probe_host)
        )
    result["tls"] = tls_info

    try:
        async with engine.tunnel(cfg) as (socks_port, _logs):
            proxy = await measurer.proxy_roundtrip(
                socks_port, samples=int(options.get("proxy_samples", 3))
            )
            result["proxy"] = proxy
            result["connected"] = bool(proxy.get("samples"))

            exit_info, speed_info = await asyncio.gather(
                measurer.exit_trace(socks_port),
                (
                    measurer.download_speed(socks_port, size_bytes=int(options.get("speed_bytes", 10_000_000)))
                    if options.get("speed_test", True)
                    else asyncio.sleep(0)
                ),
            )
            result["exit"] = exit_info
            if isinstance(speed_info, dict):
                result["speed"] = speed_info

            if exit_info.get("ok") and exit_info.get("ip"):
                exit_geo = await geo.lookup_ip(exit_info["ip"])
                result["exit"].update(exit_geo)
    except engine.EngineUnavailable as exc:
        result["error"] = f"engine unavailable: {exc}"
    except engine.EngineError as exc:
        result["error"] = str(exc)[:600]
        result["connected"] = False

    score, grade = score_result(result)
    result["score"] = score
    result["grade"] = grade
    if result["connected"] and "error" not in result:
        result["error"] = None
    return result
