export type Stats = {
  samples: number[];
  avg: number | null;
  min: number | null;
  max: number | null;
  jitter: number | null;
  loss: number;
  errors?: string[];
};

export type Summary = {
  name: string;
  protocol: string;
  server: string;
  port: number;
  network: string;
  security: string;
  sni: string;
  tls: boolean;
  path: string;
  host: string;
  service_name: string;
  flow: string;
  fingerprint: string;
  alpn: string[];
  warnings: string[];
};

export type Result = {
  connected: boolean;
  score: number;
  grade: string;
  server: string;
  port: number;
  error?: string | null;
  dns?: { ok: boolean; ips: string[]; ms: number | null };
  entry?: {
    ip: string;
    country: string;
    country_code: string;
    city: string;
    isp: string;
    asn: string;
    domain?: string;
    ip_type?: string;
    cdn?: string | null;
  };
  tcp?: Stats;
  tls?: {
    enabled: boolean;
    ok?: boolean;
    handshake_ms?: number;
    version?: string;
    cipher?: string;
    alpn?: string;
    issuer?: string;
    subject?: string;
    not_after?: string;
    days_left?: number | null;
    error?: string;
  };
  proxy?: Stats;
  exit?: {
    ok: boolean;
    ip?: string;
    loc?: string;
    colo?: string;
    warp?: string;
    tls?: string;
    http?: string;
    country?: string;
    country_code?: string;
    city?: string;
    isp?: string;
    asn?: string;
    error?: string;
  };
  speed?: {
    ok: boolean;
    mbps: number | null;
    bytes: number;
    seconds: number;
    ttfb_ms: number;
    error?: string;
  };
};

export type Item = {
  index: number;
  status: "queued" | "running" | "done" | "failed";
  summary: Summary;
  result: Result;
};

export type Job = {
  id: string;
  status: "queued" | "running" | "done" | "failed";
  error: string | null;
  total: number;
  done: number;
  elapsed: number;
  parse_errors: { line: string; error: string }[];
  items: Item[];
  ranking: number[];
  best: number | null;
};

export type AnalyzePayload = {
  input: string;
  subscription_url?: string | null;
  speed_test: boolean;
  size_mb: number;
  samples: number;
};

const BASE = "";

async function request<T>(path: string, init?: RequestInit): Promise<T> {
  const res = await fetch(`${BASE}${path}`, {
    ...init,
    headers: { "Content-Type": "application/json", ...(init?.headers || {}) },
  });
  if (!res.ok) {
    let detail = `HTTP ${res.status}`;
    try {
      const body = await res.json();
      if (typeof body?.detail === "string") detail = body.detail;
      else if (Array.isArray(body?.detail)) detail = body.detail[0]?.msg ?? detail;
    } catch {
      /* ignore */
    }
    throw new Error(detail);
  }
  return (await res.json()) as T;
}

export const api = {
  health: () =>
    request<{ status: string; version: string; engine: string; engine_ready: boolean }>("/api/health"),
  analyze: (payload: AnalyzePayload) =>
    request<{ job_id: string; total: number; parse_errors: { line: string; error: string }[] }>(
      "/api/analyze",
      { method: "POST", body: JSON.stringify(payload) },
    ),
  job: (id: string) => request<Job>(`/api/jobs/${id}`),
};
