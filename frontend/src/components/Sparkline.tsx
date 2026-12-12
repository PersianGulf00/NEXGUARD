type Props = { samples: number[]; color: string; height?: number };

export function Sparkline({ samples, color, height = 46 }: Props) {
  if (!samples.length) {
    return (
      <div style={{ height, display: "grid", placeItems: "center", color: "#5d667a", fontSize: 11 }}>
        نمونه‌ای ثبت نشد
      </div>
    );
  }
  const width = 220;
  const pad = 4;
  const max = Math.max(...samples);
  const min = Math.min(...samples);
  const span = Math.max(max - min, 1);
  const stepX = samples.length > 1 ? (width - pad * 2) / (samples.length - 1) : 0;
  const points = samples.map((value, index) => {
    const x = pad + index * stepX;
    const y = height - pad - ((value - min) / span) * (height - pad * 2);
    return [x, y] as const;
  });
  const line = points.map(([x, y], index) => `${index === 0 ? "M" : "L"}${x.toFixed(1)} ${y.toFixed(1)}`).join(" ");
  const area = `${line} L${(pad + (samples.length - 1) * stepX).toFixed(1)} ${height - pad} L${pad} ${height - pad} Z`;
  const id = `spark-${color.replace("#", "")}`;

  return (
    <svg viewBox={`0 0 ${width} ${height}`} preserveAspectRatio="none" style={{ height }}>
      <defs>
        <linearGradient id={id} x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stopColor={color} stopOpacity="0.35" />
          <stop offset="100%" stopColor={color} stopOpacity="0" />
        </linearGradient>
      </defs>
      <path d={area} fill={`url(#${id})`} />
      <path d={line} fill="none" stroke={color} strokeWidth="1.8" strokeLinejoin="round" strokeLinecap="round" />
      {points.map(([x, y], index) => (
        <circle key={index} cx={x} cy={y} r="2.1" fill={color} />
      ))}
    </svg>
  );
}
