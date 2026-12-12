import type { Job } from "../lib/api";
import { mbps, ms } from "../lib/format";
import { Bolt, Download, Gauge, Signal, Spark } from "../icons";

export function Summary({ job }: { job: Job }) {
  const done = job.items.filter((item) => item.status === "done" || item.status === "failed");
  const reachable = done.filter((item) => item.result?.connected);
  const best = job.best !== null ? job.items.find((item) => item.index === job.best) : undefined;

  const avgScore = reachable.length
    ? Math.round(reachable.reduce((sum, item) => sum + (item.result.score ?? 0), 0) / reachable.length)
    : 0;

  const latencies = reachable
    .map((item) => item.result.proxy?.avg)
    .filter((value): value is number => typeof value === "number");
  const speeds = reachable
    .map((item) => item.result.speed?.mbps)
    .filter((value): value is number => typeof value === "number");

  const bestLatency = latencies.length ? Math.min(...latencies) : null;
  const bestSpeed = speeds.length ? Math.max(...speeds) : null;

  return (
    <div className="summary-grid">
      <div className="stat">
        <div className="label">
          <Spark size={13} /> بهترین کانفیگ
        </div>
        <div className="value" style={{ fontSize: 17, marginTop: 10 }}>
          {best ? best.result.score : "—"}
          <small>/100</small>
        </div>
        <div className="sub" style={{ direction: "ltr", textAlign: "right" }}>
          {best ? best.summary.name : "هنوز محاسبه نشده"}
        </div>
      </div>

      <div className="stat">
        <div className="label">
          <Gauge size={13} /> میانگین امتیاز
        </div>
        <div className="value">
          {avgScore}
          <small>/100</small>
        </div>
        <div className="sub">
          از {reachable.length} کانفیگ سالم از {done.length}
        </div>
      </div>

      <div className="stat">
        <div className="label">
          <Signal size={13} /> کمترین تأخیر تونل
        </div>
        <div className="value">
          {ms(bestLatency)}
          <small>ms</small>
        </div>
        <div className="sub">میانگین نمونه‌های واقعی از داخل پروکسی</div>
      </div>

      <div className="stat">
        <div className="label">
          <Download size={13} /> بیشترین سرعت
        </div>
        <div className="value">
          {mbps(bestSpeed)}
          <small>mbps</small>
        </div>
        <div className="sub">دانلود واقعی از داخل تونل</div>
      </div>

      <div className="stat" style={{ gridColumn: "span 2" }}>
        <div className="label">
          <Bolt size={13} /> زمان تحلیل
        </div>
        <div className="value">
          {job.elapsed.toFixed(1)}
          <small>s</small>
        </div>
        <div className="sub">
          {job.total} کانفیگ · {job.parse_errors.length} خط نامعتبر
        </div>
      </div>
    </div>
  );
}
