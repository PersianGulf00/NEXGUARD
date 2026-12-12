import { useState } from "react";
import type { Item } from "../lib/api";
import { countryName, latencyTone, lossTone, mbps, ms, percent, speedTone, bytes } from "../lib/format";
import { ScoreRing } from "./ScoreRing";
import { Sparkline } from "./Sparkline";
import {
  Certificate,
  Chevron,
  Cloud,
  Compass,
  Download,
  Clock,
  Activity,
  Globe,
  Pin,
  Server,
  Signal,
  Waves,
  Info,
} from "../icons";

type Props = { item: Item; best: boolean; rank: number };

function protocolTone(protocol: string): string {
  switch (protocol) {
    case "vless":
      return "violet";
    case "vmess":
      return "aqua";
    case "trojan":
      return "lime";
    case "hysteria2":
      return "amber";
    case "tuic":
      return "rose";
    default:
      return "";
  }
}

export function ResultRow({ item, best, rank }: Props) {
  const [open, setOpen] = useState(rank === 1);
  const { summary, result } = item;
  const proxy = result.proxy;
  const speed = result.speed;
  const tls = result.tls;
  const exit = result.exit;
  const entry = result.entry;
  const cdn = entry?.cdn || null;

  const ageLabel =
    exit?.ok && exit.loc
      ? `${countryName(exit.country, exit.country)}${exit.colo ? ` · ${exit.colo}` : ""}`
      : null;

  return (
    <article className="row" data-best={best} style={{ animationDelay: `${Math.min(rank, 8) * 45}ms` }}>
      <div className="row-head" onClick={() => setOpen((value) => !value)}>
        <span className="idx">{rank}</span>

        <div className="row-main">
          <div className="row-title">
            <span className="row-name">{summary.name}</span>
            <span className={`chip ${protocolTone(summary.protocol)}`}>{summary.protocol}</span>
            {best && <span className="chip lime">BEST</span>}
            {cdn && (
              <span className="chip aqua">
                <Cloud size={11} />
                {cdn}
              </span>
            )}
          </div>
          <div className="row-meta">
            <span>
              {summary.server}:{summary.port}
            </span>
            <span style={{ opacity: 0.4 }}>·</span>
            <span>{summary.network.toUpperCase()}</span>
            <span style={{ opacity: 0.4 }}>·</span>
            <span>{summary.tls ? (summary.security === "reality" ? "REALITY" : "TLS") : "PLAIN"}</span>
            {ageLabel && (
              <>
                <span style={{ opacity: 0.4 }}>·</span>
                <span>{ageLabel}</span>
              </>
            )}
          </div>
        </div>

        <div className="row-metrics">
          <div className="metric">
            <div className="k">تاخیر</div>
            <div className={`v ${latencyTone(proxy?.avg)}`}>
              {ms(proxy?.avg)}
              <span style={{ fontSize: 9, opacity: 0.6 }}> ms</span>
            </div>
          </div>
          <div className="metric">
            <div className="k">سرعت</div>
            <div className={`v ${speedTone(speed?.mbps)}`}>
              {mbps(speed?.mbps)}
              <span style={{ fontSize: 9, opacity: 0.6 }}> mbps</span>
            </div>
          </div>
          <div className="metric">
            <div className="k">افت</div>
            <div className={`v ${lossTone(proxy?.loss)}`}>{percent(proxy?.loss)}</div>
          </div>
          <div className="metric">
            <div className="k">جیتر</div>
            <div className="v">{ms(proxy?.jitter)}</div>
          </div>
          <ScoreRing score={result.score} grade={result.grade} />
          <Chevron
            size={16}
            style={{
              transform: open ? "rotate(180deg)" : "none",
              transition: "transform 0.2s ease",
              color: "#6c768c",
            }}
          />
        </div>
      </div>

      {open && (
        <div className="detail">
          <div className="detail-grid">
            <div className="kv">
              <div className="k">
                <Signal size={12} /> تأخیر واقعی از داخل تونل
              </div>
              <div className="v">
                {ms(proxy?.avg)} ms {proxy?.min !== undefined && proxy?.min !== null && `(min ${ms(proxy.min)})`}
              </div>
            </div>
            <div className="kv">
              <div className="k">
                <Activity size={12} /> جیتر / افت
              </div>
              <div className="v">
                {ms(proxy?.jitter)} ms / {percent(proxy?.loss)}
              </div>
            </div>
            <div className="kv">
              <div className="k">
                <Download size={12} /> سرعت دانلود واقعی
              </div>
              <div className="v">
                {mbps(speed?.mbps)} Mbps
                {speed?.bytes ? ` · ${bytes(speed.bytes)}` : ""}
              </div>
            </div>
            <div className="kv">
              <div className="k">
                <Clock size={12} /> زمان پاسخ اول (TTFB)
              </div>
              <div className="v">{speed?.ttfb_ms ? `${ms(speed.ttfb_ms)} ms` : "—"}</div>
            </div>

            <div className="kv">
              <div className="k">
                <Certificate size={12} /> گواهی TLS
              </div>
              <div className="v">
                {tls?.enabled
                  ? tls.ok
                    ? `${tls.version} · ${tls.handshake_ms} ms · ${tls.days_left ?? "?"} روز اعتبار`
                    : `ناموفق (${tls.error ?? "handshake"})`
                  : "استفاده نمی‌شود"}
              </div>
            </div>
            <div className="kv">
              <div className="k">
                <Server size={12} /> سرور ورودی
              </div>
              <div className="v">
                {entry?.ip ?? "—"}
                {entry?.isp ? ` · ${entry.isp}` : ""}
              </div>
            </div>
            <div className="kv">
              <div className="k">
                <Pin size={12} /> موقعیت خروج
              </div>
              <div className="v">
                {exit?.ok
                  ? `${exit.ip ?? ""}${exit.loc ? ` · ${exit.loc}` : ""}${exit.colo ? ` · ${exit.colo}` : ""}`
                  : "قابل اندازه‌گیری نبود"}
              </div>
            </div>
            <div className="kv">
              <div className="k">
                <Globe size={12} /> مسیر / CDN
              </div>
              <div className="v">
                {cdn ? `${cdn}${entry?.asn ? ` · ${entry.asn}` : ""}` : entry?.asn ? `بدون CDN · ${entry.asn}` : "—"}
                {exit?.warp ? ` · WARP ${exit.warp}` : ""}
              </div>
            </div>
            <div className="kv">
              <div className="k">
                <Compass size={12} /> DNS
              </div>
              <div className="v">
                {result.dns?.ok ? `${result.dns.ips.slice(0, 2).join(", ")} · ${result.dns.ms} ms` : "ناموفق"}
              </div>
            </div>
            <div className="kv">
              <div className="k">
                <Server size={12} /> اتصال TCP مستقیم
              </div>
              <div className="v">
                {ms(result.tcp?.avg)} ms · افت {percent(result.tcp?.loss)}
              </div>
            </div>
            <div className="kv wide">
              <div className="k">
                <Waves size={12} /> مشخصات کانفیگ
              </div>
              <div className="v" style={{ fontFamily: "var(--font-mono)" }}>
                {[
                  summary.sni && `sni=${summary.sni}`,
                  summary.host && `host=${summary.host}`,
                  summary.path && `path=${summary.path}`,
                  summary.flow && `flow=${summary.flow}`,
                  summary.fingerprint && `fp=${summary.fingerprint}`,
                  summary.service_name && `service=${summary.service_name}`,
                  summary.alpn.length > 0 && `alpn=${summary.alpn.join(",")}`,
                ]
                  .filter(Boolean)
                  .join("   ") || "پارامتر اضافه‌ای ندارد"}
              </div>
            </div>
          </div>

          <div className="detail-grid">
            <div className="spark">
              <div className="head">
                <span>نمونه‌های تأخیر تونل (ms)</span>
                <span className="mono">{proxy?.samples?.join(" / ") ?? "—"}</span>
              </div>
              <Sparkline samples={proxy?.samples ?? []} color="#22D3EE" />
            </div>
            <div className="spark">
              <div className="head">
                <span>تأخیر TCP مستقیم (ms)</span>
                <span className="mono">{result.tcp?.samples?.join(" / ") ?? "—"}</span>
              </div>
              <Sparkline samples={result.tcp?.samples ?? []} color="#8B7BFF" />
            </div>
          </div>

          {result.error && (
            <div className="err">
              <Info size={13} style={{ verticalAlign: "-2px", marginInlineEnd: 6 }} />
              {result.error}
            </div>
          )}

          {summary.warnings.length > 0 && (
            <div className="err" style={{ color: "#ffd79a", background: "rgba(255,187,56,.07)", borderColor: "rgba(255,187,56,.22)" }}>
              {summary.warnings.join(" · ")}
            </div>
          )}
        </div>
      )}
    </article>
  );
}
