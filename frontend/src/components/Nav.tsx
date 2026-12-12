import { useEffect, useState } from "react";
import { api } from "../lib/api";
import { BrandMark, Terminal, ArrowOut, Globe, Layers } from "../icons";

export function Nav() {
  const [engine, setEngine] = useState<{ ready: boolean; label: string }>({
    ready: false,
    label: "در حال بررسی موتور",
  });

  useEffect(() => {
    let alive = true;
    api
      .health()
      .then((h) => {
        if (!alive) return;
        setEngine({
          ready: h.engine_ready,
          label: h.engine_ready ? "موتور تست آماده" : "موتور تست در دسترس نیست",
        });
      })
      .catch(() => alive && setEngine({ ready: false, label: "ارتباط با سرور قطع است" }));
    return () => {
      alive = false;
    };
  }, []);

  return (
    <header className="nav">
      <div className="shell nav-inner">
        <a className="brand" href="#top">
          <span className="brand-mark">
            <BrandMark size={22} />
          </span>
          <span className="brand-word">NEXA</span>
          <span className="brand-sub hidden-sm">CONFIG INTELLIGENCE</span>
        </a>

        <nav className="nav-links">
          <a className="nav-link hidden-sm" href="#analyze">
            <Layers size={15} style={{ display: "inline-block", verticalAlign: "-3px", marginInlineEnd: 6 }} />
            تحلیل
          </a>
          <a className="nav-link hidden-sm" href="#how">
            <Globe size={15} style={{ display: "inline-block", verticalAlign: "-3px", marginInlineEnd: 6 }} />
            چطور کار می‌کند
          </a>
          <a className="nav-link hidden-sm" href="/api/docs" target="_blank" rel="noreferrer">
            <Terminal size={15} style={{ display: "inline-block", verticalAlign: "-3px", marginInlineEnd: 6 }} />
            API
            <ArrowOut size={12} style={{ display: "inline-block", verticalAlign: "-1px", marginInlineStart: 4 }} />
          </a>
          <span className="engine-pill" title={engine.label}>
            <i className={`dot${engine.ready ? "" : " off"}`} />
            <span style={{ direction: "ltr" }}>{engine.ready ? "engine online" : "engine offline"}</span>
          </span>
        </nav>
      </div>
    </header>
  );
}
