import type { Job } from "../lib/api";
import { Refresh } from "../icons";

export function Progress({ job }: { job: Job }) {
  const ratio = job.total === 0 ? 0 : (job.done / job.total) * 100;
  const running = job.items.filter((item) => item.status === "running" || item.status === "queued");

  return (
    <section className="card progress-panel">
      <div className="progress-head">
        <Refresh size={15} className="spin" />
        <span>در حال تست {job.total} کانفیگ…</span>
        <span className="mono">
          {job.done}/{job.total}
        </span>
      </div>
      <div className="track">
        <i style={{ width: `${Math.max(ratio, 2)}%` }} />
      </div>
      {running.length > 0 && (
        <div className="running-list">
          {running.slice(0, 4).map((item) => (
            <div key={item.index} className={`running-row${item.status === "running" ? " shimmer" : ""}`}>
              <span style={{ color: "#6c768c" }}>#{item.index + 1}</span>
              <span className="name">
                {item.summary.name} · {item.summary.server}:{item.summary.port}
              </span>
            </div>
          ))}
          {running.length > 4 && (
            <div className="running-row">
              <span style={{ color: "#6c768c" }}>+{running.length - 4}</span>
              <span className="name">در صف بررسی</span>
            </div>
          )}
        </div>
      )}
    </section>
  );
}
