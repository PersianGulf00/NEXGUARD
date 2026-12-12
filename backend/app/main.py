"""NEXA analysis API."""

from __future__ import annotations

import asyncio
import time
from typing import Any

from fastapi import FastAPI, HTTPException, Request
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from . import __version__, engine, jobs
from .parser import parse_many
from .subscription import SubscriptionError, fetch_subscription

MAX_CONFIGS = 20
RATE_WINDOW = 600
RATE_LIMIT = 12
HITS: dict[str, list[float]] = {}

app = FastAPI(title="NEXA", version=__version__, docs_url="/api/docs", openapi_url="/api/openapi.json")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)


class AnalyzeRequest(BaseModel):
    input: str = Field(default="", max_length=200_000)
    subscription_url: str | None = Field(default=None, max_length=2048)
    speed_test: bool = True
    size_mb: int = Field(default=10, ge=1, le=50)
    samples: int = Field(default=4, ge=2, le=6)
    concurrency: int = Field(default=3, ge=1, le=4)


class AnalyzeResponse(BaseModel):
    job_id: str
    total: int
    parse_errors: list[dict[str, str]]


def _client_ip(request: Request) -> str:
    forwarded = request.headers.get("x-forwarded-for", "")
    if forwarded:
        return forwarded.split(",")[0].strip()
    if request.headers.get("cf-connecting-ip"):
        return request.headers["cf-connecting-ip"]
    return request.client.host if request.client else "unknown"


def _check_rate(ip: str) -> None:
    now = time.time()
    hits = [stamp for stamp in HITS.get(ip, []) if now - stamp < RATE_WINDOW]
    if len(hits) >= RATE_LIMIT:
        raise HTTPException(status_code=429, detail="too many analyses, try again in a few minutes")
    hits.append(now)
    HITS[ip] = hits
    if len(HITS) > 5000:
        for key in [k for k, v in HITS.items() if not v or now - v[-1] > RATE_WINDOW]:
            HITS.pop(key, None)


@app.get("/api/health")
async def health() -> dict[str, Any]:
    return {
        "status": "ok",
        "version": __version__,
        "engine": engine.binary_version(),
        "engine_ready": engine.binary_available(),
        "time": int(time.time()),
    }


@app.post("/api/analyze", response_model=AnalyzeResponse)
async def analyze(payload: AnalyzeRequest, request: Request) -> AnalyzeResponse:
    _check_rate(_client_ip(request))

    text = payload.input or ""
    if payload.subscription_url:
        try:
            text = f"{text}\n{await fetch_subscription(payload.subscription_url)}"
        except SubscriptionError as exc:
            raise HTTPException(status_code=400, detail=str(exc)) from exc

    configs, errors = parse_many(text)
    if not configs:
        detail = "no valid configuration found"
        if errors:
            detail = errors[0]["error"]
        raise HTTPException(status_code=400, detail=detail)
    if len(configs) > MAX_CONFIGS:
        configs = configs[:MAX_CONFIGS]

    job = jobs.create_job(
        configs,
        errors[:8],
        {
            "speed_test": payload.speed_test,
            "speed_bytes": payload.size_mb * 1_000_000,
            "ping_samples": payload.samples,
            "proxy_samples": 3,
            "concurrency": payload.concurrency,
        },
    )
    return AnalyzeResponse(job_id=job.id, total=len(job.items), parse_errors=errors[:8])


@app.get("/api/jobs/{job_id}")
async def job_detail(job_id: str) -> dict[str, Any]:
    job = jobs.get_job(job_id)
    if job is None:
        raise HTTPException(status_code=404, detail="job not found or expired")
    return job.to_dict()


@app.get("/api/jobs/{job_id}/wait")
async def job_wait(job_id: str, timeout: float = 25.0) -> dict[str, Any]:
    job = jobs.get_job(job_id)
    if job is None:
        raise HTTPException(status_code=404, detail="job not found or expired")
    deadline = time.time() + min(timeout, 25)
    while job.status in {"queued", "running"} and time.time() < deadline:
        await asyncio.sleep(0.4)
    return job.to_dict()
