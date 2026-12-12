export const GRADE_COLORS: Record<string, string> = {
  S: "#B6FF3D",
  A: "#22D3EE",
  B: "#8B7BFF",
  C: "#FFBB38",
  D: "#FF5F7E",
  unreachable: "#FF5F7E",
};

export function gradeColor(grade: string): string {
  return GRADE_COLORS[grade] ?? "#8B7BFF";
}

export function ms(value: number | null | undefined): string {
  if (value === null || value === undefined || Number.isNaN(value)) return "—";
  if (value < 10) return `${value.toFixed(1)}`;
  return `${Math.round(value)}`;
}

export function mbps(value: number | null | undefined): string {
  if (value === null || value === undefined) return "—";
  if (value >= 100) return `${Math.round(value)}`;
  if (value >= 10) return value.toFixed(1);
  return value.toFixed(2);
}

export function percent(value: number | null | undefined): string {
  if (value === null || value === undefined) return "—";
  return `${Math.round(value * 100)}%`;
}

export function bytes(value: number | undefined): string {
  if (!value) return "0";
  if (value >= 1_000_000) return `${(value / 1_000_000).toFixed(1)} MB`;
  if (value >= 1000) return `${(value / 1000).toFixed(0)} KB`;
  return `${value} B`;
}

/** Quality classes used across metrics. */
export function latencyTone(value: number | null | undefined): string {
  if (value === null || value === undefined) return "";
  if (value <= 180) return "good";
  if (value <= 400) return "ok";
  if (value <= 800) return "warn";
  return "bad";
}

export function speedTone(value: number | null | undefined): string {
  if (value === null || value === undefined) return "";
  if (value >= 40) return "good";
  if (value >= 12) return "ok";
  if (value >= 3) return "warn";
  return "bad";
}

export function lossTone(value: number | undefined): string {
  if (value === undefined) return "";
  if (value === 0) return "good";
  if (value <= 0.2) return "ok";
  if (value <= 0.5) return "warn";
  return "bad";
}

const COUNTRY_FALLBACK: Record<string, string> = {
  IR: "ایران",
  DE: "آلمان",
  NL: "هلند",
  FR: "فرانسه",
  GB: "بریتانیا",
  US: "آمریکا",
  TR: "ترکیه",
  AE: "امارات",
  RU: "روسیه",
  FI: "فنلاند",
  SE: "سوئد",
  PL: "لهستان",
  AT: "اتریش",
  CH: "سوئیس",
  CA: "کانادا",
  SG: "سنگاپور",
  JP: "ژاپن",
  HK: "هنگ‌کنگ",
  IN: "هند",
  IT: "ایتالیا",
  ES: "اسپانیا",
  UA: "اوکراین",
  RO: "رومانی",
};

export function countryName(codeOrName?: string, fallback?: string): string {
  if (fallback) return fallback;
  if (!codeOrName) return "نامشخص";
  return COUNTRY_FALLBACK[codeOrName.toUpperCase()] ?? codeOrName;
}

export function relativeTime(seconds: number): string {
  if (seconds < 60) return `${Math.round(seconds)} ثانیه`;
  const minutes = Math.floor(seconds / 60);
  return `${minutes} دقیقه و ${Math.round(seconds % 60)} ثانیه`;
}
