import { useMemo, useState } from "react";
import { Bolt, Download, Link, Refresh, Spark, Terminal, Trash, Waves, Clock, Signal } from "../icons";

type Mode = "configs" | "sub";

type Props = {
  onSubmit: (payload: {
    input: string;
    subscription_url: string | null;
    speed_test: boolean;
    size_mb: number;
    samples: number;
  }) => void;
  busy: boolean;
};

export function Console({ onSubmit, busy }: Props) {
  const [mode, setMode] = useState<Mode>("configs");
  const [text, setText] = useState("");
  const [url, setUrl] = useState("");
  const [speedTest, setSpeedTest] = useState(true);
  const [sizeMb, setSizeMb] = useState(10);
  const [samples, setSamples] = useState(4);

  const lineCount = useMemo(
    () => text.split(/\r?\n/).filter((line) => line.trim().length > 0).length,
    [text],
  );

  const canSubmit = !busy && (mode === "sub" ? url.trim().length > 8 : text.trim().length > 8);

  const submit = () => {
    if (!canSubmit) return;
    onSubmit({
      input: mode === "configs" ? text : "",
      subscription_url: mode === "sub" ? url.trim() : null,
      speed_test: speedTest,
      size_mb: sizeMb,
      samples,
    });
  };

  const paste = async () => {
    try {
      const clip = await navigator.clipboard.readText();
      if (mode === "sub") setUrl(clip.trim());
      else setText((prev) => (prev ? `${prev}\n${clip.trim()}` : clip.trim()));
    } catch {
      /* clipboard permission denied */
    }
  };

  return (
    <section className="card console" id="analyze">
      <div className="console-head">
        <span className="console-title">ورودی تست</span>
        <div className="tabs">
          <button
            type="button"
            className="tab"
            data-active={mode === "configs"}
            onClick={() => setMode("configs")}
          >
            <Terminal size={14} />
            لینک کانفیگ
          </button>
          <button
            type="button"
            className="tab"
            data-active={mode === "sub"}
            onClick={() => setMode("sub")}
          >
            <Link size={14} />
            لینک سابسکریپشن
          </button>
        </div>
        <div className="console-tools">
          <button type="button" className="btn ghost small" onClick={paste}>
            <Spark size={13} />
            چسباندن
          </button>
          <button
            type="button"
            className="btn ghost small"
            onClick={() => {
              setText("");
              setUrl("");
            }}
          >
            <Trash size={13} />
            پاک کردن
          </button>
        </div>
      </div>

      {mode === "configs" ? (
        <div className="input-wrap">
          <textarea
            className="code-input"
            spellCheck={false}
            value={text}
            onChange={(event) => setText(event.target.value)}
            placeholder={"vless://uuid@host:443?security=tls&sni=example.com#my-node\nvmess://eyJ2IjoiMiIsInBzIjoi...\ntrojan://password@host:443#backup\nss://YWVzLTI1Ni1nY206cGFzcw==@host:8388#ss-node"}
          />
          <div className="input-foot">
            <span>هر خط یک کانفیگ</span>
            <span style={{ opacity: 0.4 }}>·</span>
            <span className="mono">{lineCount} خط</span>
            <span style={{ opacity: 0.4 }}>·</span>
            <span>حداکثر ۲۰ کانفیگ در هر تحلیل</span>
          </div>
        </div>
      ) : (
        <div className="input-wrap">
          <input
            className="url-input"
            spellCheck={false}
            value={url}
            onChange={(event) => setUrl(event.target.value)}
            placeholder="https://example.com/sub/abcdef?token=..."
            onKeyDown={(event) => event.key === "Enter" && submit()}
          />
          <div className="input-foot">
            <span>لینک سابسکریپشن (base64، json یا متن ساده)</span>
            <span style={{ opacity: 0.4 }}>·</span>
            <span>همه‌ی کانفیگ‌ها به‌صورت خودکار استخراج می‌شوند</span>
          </div>
        </div>
      )}

      <div className="controls">
        <button
          type="button"
          className="control"
          onClick={() => setSpeedTest((value) => !value)}
          style={{ cursor: "pointer" }}
        >
          <Download size={15} />
          تست سرعت واقعی
          <span className="switch" data-on={speedTest} />
        </button>

        <label className="control">
          <Waves size={15} />
          حجم تست
          <select
            className="seg"
            value={sizeMb}
            disabled={!speedTest}
            onChange={(event) => setSizeMb(Number(event.target.value))}
          >
            <option value={5}>۵ مگابایت</option>
            <option value={10}>۱۰ مگابایت</option>
            <option value={20}>۲۰ مگابایت</option>
            <option value={50}>۵۰ مگابایت</option>
          </select>
        </label>

        <label className="control">
          <Signal size={15} />
          نمونه پینگ
          <select className="seg" value={samples} onChange={(event) => setSamples(Number(event.target.value))}>
            <option value={2}>۲</option>
            <option value={4}>۴</option>
            <option value={6}>۶</option>
          </select>
        </label>

        <span className="control" style={{ borderStyle: "dashed" }}>
          <Clock size={15} />
          هر تست حدود ۵ تا ۳۰ ثانیه
        </span>

        <div style={{ marginInlineStart: "auto" }}>
          <button type="button" className="btn" disabled={!canSubmit} onClick={submit}>
            {busy ? <Refresh size={16} className="spin" /> : <Bolt size={16} />}
            {busy ? "در حال تحلیل…" : "شروع تحلیل"}
          </button>
        </div>
      </div>
    </section>
  );
}
