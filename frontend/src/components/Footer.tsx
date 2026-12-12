import { BrandMark, ArrowOut } from "../icons";

export function Footer() {
  return (
    <footer className="footer">
      <div className="shell footer-inner">
        <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
          <BrandMark size={22} />
          <span style={{ letterSpacing: "0.12em", fontFamily: "var(--font-display)", fontSize: 12 }}>NEXA</span>
          <span>— موتور تحلیل کیفیت کانفیگ</span>
        </div>
        <div style={{ display: "flex", gap: 18, alignItems: "center" }}>
          <a href="/api/docs" target="_blank" rel="noreferrer">
            مستندات API <ArrowOut size={11} style={{ display: "inline-block", verticalAlign: "-1px" }} />
          </a>
          <span className="mono" style={{ opacity: 0.6 }}>
            v1.0
          </span>
        </div>
      </div>
    </footer>
  );
}
