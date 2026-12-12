import { useEffect, useMemo, useRef, useState } from "react";
import { Console } from "./components/Console";
import { Footer } from "./components/Footer";
import { Nav } from "./components/Nav";
import { Progress } from "./components/Progress";
import { ResultRow } from "./components/ResultRow";
import { Summary } from "./components/Summary";
import { api, type Job } from "./lib/api";
import { Filter, Gauge, Info, Layers, Radar, Shield, Signal, Terminal, Bolt } from "./icons";

type SortKey = "score" | "latency" | "speed";

const STEPS = [
  {
    icon: <Terminal size={18} />,
    title: "دریافت ورودی",
    body: "لینک کانفیگ‌های vless، vmess، trojan، ss، hysteria2 و tuic یا یک لینک سابسکریپشن را می‌گیریم و تک‌تک را پارس می‌کنیم.",
  },
  {
    icon: <Layers size={18} />,
    title: "ساخت تونل واقعی",
    body: "برای هر کانفیگ یک نمونه‌ی sing-box ساخته می‌شود تا ترافیک واقعی از داخل همان تونل عبور کند، نه یک پینگ ساده.",
  },
  {
    icon: <Radar size={18} />,
    title: "اندازه‌گیری",
    body: "تأخیر، جیتر، افت بسته، دست‌دادن TLS، موقعیت خروج، وضعیت CDN و سرعت دانلود واقعی ثبت می‌شود.",
  },
  {
    icon: <Gauge size={18} />,
    title: "امتیاز نهایی",
    body: "همه‌ی معیارها با وزن مشخص ترکیب می‌شوند و امتیاز ۰ تا ۱۰۰ با درجه‌ی S تا D به هر کانفیگ داده می‌شود.",
  },
];

export default function App() {
  const [job, setJob] = useState<Job | null>(null);
  const [jobId, setJobId] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [sort, setSort] = useState<SortKey>("score");
  const resultsRef = useRef<HTMLDivElement | null>(null);

  const run = async (payload: {
    input: string;
    subscription_url: string | null;
    speed_test: boolean;
    size_mb: number;
    samples: number;
  }) => {
    setError(null);
    setBusy(true);
    setJob(null);
    setJobId(null);
    try {
      const res = await api.analyze(payload);
      setJobId(res.job_id);
      window.setTimeout(
        () => resultsRef.current?.scrollIntoView({ behavior: "smooth", block: "start" }),
        220,
      );
    } catch (err) {
      setError(err instanceof Error ? err.message : "خطای ناشناخته");
      setBusy(false);
    }
  };

  useEffect(() => {
    if (!jobId) return;
    let stopped = false;
    let timer = 0;

    const tick = async () => {
      try {
        const next = await api.job(jobId);
        if (stopped) return;
        setJob(next);
        if (next.status === "done" || next.status === "failed") {
          setBusy(false);
          return;
        }
        timer = window.setTimeout(tick, 700);
      } catch (err) {
        if (stopped) return;
        setError(err instanceof Error ? err.message : "ارتباط با سرور قطع شد");
        setBusy(false);
      }
    };
    void tick();

    return () => {
      stopped = true;
      window.clearTimeout(timer);
    };
  }, [jobId]);

  const ordered = useMemo(() => {
    if (!job) return [];
    const items = job.items.filter((item) => item.result);
    const ranked = [...items];
    if (sort === "score") {
      ranked.sort((a, b) => (b.result.score ?? 0) - (a.result.score ?? 0));
    } else if (sort === "latency") {
      ranked.sort(
        (a, b) => (a.result.proxy?.avg ?? Number.MAX_SAFE_INTEGER) - (b.result.proxy?.avg ?? Number.MAX_SAFE_INTEGER),
      );
    } else {
      ranked.sort((a, b) => (b.result.speed?.mbps ?? -1) - (a.result.speed?.mbps ?? -1));
    }
    return ranked;
  }, [job, sort]);

  return (
    <div className="site" id="top">
      <div className="aurora">
        <span />
        <span />
        <span />
      </div>
      <div className="grain" />

      <Nav />

      <main>
        <div className="shell">
          <section className="hero">
            <span className="kicker">
              <Bolt size={14} />
              تست واقعی، نه حدس — <b>تونل زنده + سرعت سنج</b>
            </span>
            <h1 className="title">
              کیفیت هر کانفیگ را
              <br />
              <span className="grad">با عدد ببین</span>
            </h1>
            <p className="lede">
              لینک کانفیگ یا سابسکریپشن را بده؛ NEXA برای هر کدام یک تونل واقعی بالا می‌آورد و
              تأخیر، پایداری، وضعیت TLS و CDN، موقعیت خروج و سرعت دانلود را اندازه می‌گیرد — بعد همه را
              با یک امتیاز روشن مقایسه می‌کند.
            </p>
            <div className="hero-badges">
              <span className="pill">
                <Signal size={13} /> پینگ واقعی از داخل تونل
              </span>
              <span className="pill">
                <Shield size={13} /> تحلیل TLS و گواهی
              </span>
              <span className="pill">
                <Radar size={13} /> تشخیص CDN و موقعیت خروج
              </span>
              <span className="pill">
                <Gauge size={13} /> امتیاز S تا D
              </span>
            </div>
          </section>

          <Console onSubmit={run} busy={busy} />

          {error && (
            <div className="alert">
              <Info size={15} />
              <span>{error}</span>
            </div>
          )}

          {job && job.parse_errors.length > 0 && (
            <div className="alert" style={{ borderColor: "rgba(255,187,56,.25)", background: "rgba(255,187,56,.07)", color: "#ffd79a" }}>
              <Info size={15} />
              <span>
                {job.parse_errors.length} خط قابل خواندن نبود — مثلاً:{" "}
                <span className="mono">{job.parse_errors[0].error}</span>
              </span>
            </div>
          )}

          <div ref={resultsRef} style={{ scrollMarginTop: 90 }}>
            {busy && jobId && job && job.status !== "done" && <Progress job={job} />}
            {busy && !job && <Progress job={{ id: "pending", status: "running", error: null, total: 1, done: 0, elapsed: 0, parse_errors: [], items: [], ranking: [], best: null }} />}

            {job && (
              <>
                <div className="section-head">
                  <h2>خلاصه‌ی تحلیل</h2>
                  <span className="hint">مرتب‌سازی بر اساس {sort === "score" ? "امتیاز" : sort === "latency" ? "تأخیر" : "سرعت"}</span>
                  <div className="tabs" style={{ marginInlineStart: "auto" }}>
                    <button className="tab" data-active={sort === "score"} onClick={() => setSort("score")}>
                      <Gauge size={13} /> امتیاز
                    </button>
                    <button className="tab" data-active={sort === "latency"} onClick={() => setSort("latency")}>
                      <Signal size={13} /> تأخیر
                    </button>
                    <button className="tab" data-active={sort === "speed"} onClick={() => setSort("speed")}>
                      <Bolt size={13} /> سرعت
                    </button>
                  </div>
                </div>

                <Summary job={job} />

                <div className="section-head">
                  <h2>نتیجه‌ی کانفیگ‌ها</h2>
                  <span className="hint">
                    <Filter size={12} style={{ display: "inline-block", verticalAlign: "-2px", marginInlineEnd: 5 }} />
                    روی هر ردیف بزنید تا جزئیات کامل باز شود
                  </span>
                </div>

                <div className="results">
                  {ordered.map((item, index) => (
                    <ResultRow key={item.index} item={item} best={job.best === item.index} rank={index + 1} />
                  ))}
                </div>

                {ordered.length === 0 && job.status === "done" && (
                  <div className="empty">هیچ کانفیگی قابل تست نبود. لینک‌ها را بررسی کنید.</div>
                )}
              </>
            )}
          </div>

          <section id="how" style={{ marginTop: 70 }}>
            <div className="section-head">
              <h2>چطور کار می‌کند</h2>
              <span className="hint">چهار مرحله، از لینک خام تا امتیاز نهایی</span>
            </div>
            <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(240px, 1fr))", gap: 12 }}>
              {STEPS.map((step, index) => (
                <div key={step.title} className="card" style={{ padding: "18px 18px 16px" }}>
                  <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                    <span
                      style={{
                        width: 34,
                        height: 34,
                        borderRadius: 11,
                        display: "grid",
                        placeItems: "center",
                        color: "#cdd5ea",
                        background: "rgba(255,255,255,.05)",
                        border: "1px solid rgba(255,255,255,.08)",
                      }}
                    >
                      {step.icon}
                    </span>
                    <span className="mono" style={{ fontSize: 11, color: "#5d667a" }}>
                      0{index + 1}
                    </span>
                  </div>
                  <h3 style={{ fontSize: 15, margin: "14px 0 8px", fontWeight: 600 }}>{step.title}</h3>
                  <p style={{ margin: 0, fontSize: 12.5, lineHeight: 1.95, color: "#8e97ab" }}>{step.body}</p>
                </div>
              ))}
            </div>
          </section>
        </div>
      </main>

      <Footer />
    </div>
  );
}
