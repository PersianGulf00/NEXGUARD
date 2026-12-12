/**
 * Bespoke icon set — every glyph is drawn for NEXA on a 24px grid.
 * No emoji, no third-party icon package.
 */
import type { CSSProperties, ReactNode } from "react";

type IconProps = {
  size?: number;
  className?: string;
  strokeWidth?: number;
  style?: CSSProperties;
};

function Glyph({
  children,
  size = 18,
  className,
  strokeWidth = 1.6,
  style,
}: IconProps & { children: ReactNode }) {
  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth={strokeWidth}
      strokeLinecap="round"
      strokeLinejoin="round"
      className={className}
      style={style}
      aria-hidden="true"
      focusable="false"
    >
      {children}
    </svg>
  );
}

export const BrandMark = ({ size = 34 }: { size?: number }) => (
  <svg width={size} height={size} viewBox="0 0 64 64" fill="none" aria-hidden="true">
    <defs>
      <linearGradient id="nexa-mark" x1="8" y1="4" x2="56" y2="60" gradientUnits="userSpaceOnUse">
        <stop stopColor="#8B7BFF" />
        <stop offset="0.55" stopColor="#4F8DFF" />
        <stop offset="1" stopColor="#22D3EE" />
      </linearGradient>
    </defs>
    <path
      d="M20 44V20l24 24V20"
      stroke="url(#nexa-mark)"
      strokeWidth="4.2"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
    <circle cx="20" cy="20" r="3.2" fill="#22D3EE" />
    <circle cx="44" cy="44" r="3.2" fill="#8B7BFF" />
  </svg>
);

export const Bolt = (p: IconProps) => (
  <Glyph {...p}>
    <path d="M13.5 3 5 13.2h5.4L10 21l9-10.6h-5.6L13.5 3Z" />
  </Glyph>
);

export const Gauge = (p: IconProps) => (
  <Glyph {...p}>
    <path d="M4 17a9 9 0 1 1 16 0" />
    <path d="M12 17 16.2 10.6" />
    <circle cx="12" cy="17" r="1.4" />
  </Glyph>
);

export const Globe = (p: IconProps) => (
  <Glyph {...p}>
    <circle cx="12" cy="12" r="8.5" />
    <path d="M3.5 12h17M12 3.5c2.4 2.3 3.6 5.3 3.6 8.5S14.4 18.2 12 20.5c-2.4-2.3-3.6-5.3-3.6-8.5S9.6 5.8 12 3.5Z" />
  </Glyph>
);

export const Shield = (p: IconProps) => (
  <Glyph {...p}>
    <path d="M12 3 5 5.7v5.6c0 4.2 2.9 7.6 7 9.7 4.1-2.1 7-5.5 7-9.7V5.7L12 3Z" />
    <path d="m9 12 2.2 2.2L15.4 10" />
  </Glyph>
);

export const Waves = (p: IconProps) => (
  <Glyph {...p}>
    <path d="M3 9.5c1.8-2 3.2-2 5 0s3.2 2 5 0 3.2-2 5 0" />
    <path d="M3 14.5c1.8-2 3.2-2 5 0s3.2 2 5 0 3.2-2 5 0" />
    <path d="M3 19.5c1.8-2 3.2-2 5 0s3.2 2 5 0 3.2-2 5 0" opacity=".45" />
  </Glyph>
);

export const Layers = (p: IconProps) => (
  <Glyph {...p}>
    <path d="m12 3 8.5 4.6L12 12.2 3.5 7.6 12 3Z" />
    <path d="m4 12.4 8 4.4 8-4.4" />
    <path d="m4 16.9 8 4.4 8-4.4" opacity=".5" />
  </Glyph>
);

export const Radar = (p: IconProps) => (
  <Glyph {...p}>
    <path d="M12 12 19 5.6" />
    <path d="M19.4 11.3A7.8 7.8 0 1 1 12.7 4.6" />
    <path d="M16 11.6A4 4 0 1 1 12.4 8" />
    <circle cx="12" cy="12" r="1.2" fill="currentColor" stroke="none" />
  </Glyph>
);

export const Download = (p: IconProps) => (
  <Glyph {...p}>
    <path d="M12 4v9.5" />
    <path d="m8.2 10.4 3.8 3.8 3.8-3.8" />
    <path d="M5 17.5h14" />
    <path d="M5 20.5h14" opacity=".45" />
  </Glyph>
);

export const Activity = (p: IconProps) => (
  <Glyph {...p}>
    <path d="M3 13h3.4l2.2-6.2 3.1 12 2.6-8.6 1.7 2.8H21" />
  </Glyph>
);

export const Clock = (p: IconProps) => (
  <Glyph {...p}>
    <circle cx="12" cy="12" r="8.5" />
    <path d="M12 7.4V12l3.2 2" />
  </Glyph>
);

export const Pin = (p: IconProps) => (
  <Glyph {...p}>
    <path d="M12 21s6.2-5.4 6.2-10.1A6.2 6.2 0 0 0 12 4.7a6.2 6.2 0 0 0-6.2 6.2C5.8 15.6 12 21 12 21Z" />
    <circle cx="12" cy="10.7" r="2.2" />
  </Glyph>
);

export const Link = (p: IconProps) => (
  <Glyph {...p}>
    <path d="M10.2 13.8 13.8 10.2" />
    <path d="M8.4 15.6 6.7 17.3a3.6 3.6 0 0 1-5-5l2.5-2.5a3.6 3.6 0 0 1 5 0" />
    <path d="M15.6 8.4l1.7-1.7a3.6 3.6 0 0 1 5 5l-2.5 2.5a3.6 3.6 0 0 1-5 0" />
  </Glyph>
);

export const Spark = (p: IconProps) => (
  <Glyph {...p}>
    <path d="M12 3.5 13.8 9l5.5 1.8-5.5 1.8L12 18l-1.8-5.4L4.7 10.8 10.2 9 12 3.5Z" />
    <path d="M18.6 16.2l.7 1.9 1.9.7-1.9.7-.7 1.9-.7-1.9-1.9-.7 1.9-.7.7-1.9Z" opacity=".55" />
  </Glyph>
);

export const Filter = (p: IconProps) => (
  <Glyph {...p}>
    <path d="M4 6h16" />
    <path d="M7 12h10" />
    <path d="M10 18h4" />
  </Glyph>
);

export const Refresh = (p: IconProps) => (
  <Glyph {...p}>
    <path d="M20 12a8 8 0 1 1-2.6-5.9" />
    <path d="M20 4v4.4h-4.4" />
  </Glyph>
);

export const Copy = (p: IconProps) => (
  <Glyph {...p}>
    <rect x="9" y="9" width="11.5" height="11.5" rx="2.6" />
    <path d="M15 6.4A2.4 2.4 0 0 0 12.6 4H6.2A2.2 2.2 0 0 0 4 6.2v6.4A2.4 2.4 0 0 0 6.4 15" opacity=".55" />
  </Glyph>
);

export const Check = (p: IconProps) => (
  <Glyph {...p}>
    <path d="m5 12.8 4.2 4.2L19 6.6" />
  </Glyph>
);

export const Close = (p: IconProps) => (
  <Glyph {...p}>
    <path d="M6 6l12 12M18 6 6 18" />
  </Glyph>
);

export const Chevron = (p: IconProps) => (
  <Glyph {...p}>
    <path d="m6 9.5 6 6 6-6" />
  </Glyph>
);

export const Terminal = (p: IconProps) => (
  <Glyph {...p}>
    <rect x="3" y="4.5" width="18" height="15" rx="3" />
    <path d="m7.6 10 2.2 2.2-2.2 2.2" />
    <path d="M12.4 14.4H16" />
  </Glyph>
);

export const Cloud = (p: IconProps) => (
  <Glyph {...p}>
    <path d="M7.4 18h9.2a3.9 3.9 0 0 0 .5-7.8 5.6 5.6 0 0 0-10.7-1A3.6 3.6 0 0 0 7.4 18Z" />
  </Glyph>
);

export const Certificate = (p: IconProps) => (
  <Glyph {...p}>
    <rect x="4" y="3.6" width="16" height="12.4" rx="2.6" />
    <path d="M8.4 8.2h7.2M8.4 11.4h4.4" />
    <path d="M10.2 16v4.4l2.2-1.6 2.2 1.6V16" />
  </Glyph>
);

export const ArrowOut = (p: IconProps) => (
  <Glyph {...p}>
    <path d="M8 16 16.4 7.6" />
    <path d="M9.6 7.6h6.8v6.8" />
  </Glyph>
);

export const Trash = (p: IconProps) => (
  <Glyph {...p}>
    <path d="M4.6 7.2h14.8" />
    <path d="M9.4 4.6h5.2" />
    <path d="M6.6 7.2 7.5 19a1.6 1.6 0 0 0 1.6 1.5h5.8A1.6 1.6 0 0 0 16.5 19l.9-11.8" />
    <path d="M10.4 11v6M13.6 11v6" opacity=".6" />
  </Glyph>
);

export const Play = (p: IconProps) => (
  <Glyph {...p}>
    <path d="M8.4 5.6 18.6 12 8.4 18.4V5.6Z" />
  </Glyph>
);

export const Info = (p: IconProps) => (
  <Glyph {...p}>
    <circle cx="12" cy="12" r="8.5" />
    <path d="M12 11v5.4" />
    <circle cx="12" cy="7.9" r=".9" fill="currentColor" stroke="none" />
  </Glyph>
);

export const Signal = (p: IconProps) => (
  <Glyph {...p}>
    <path d="M4 20v-4" />
    <path d="M9.3 20V12" />
    <path d="M14.6 20V8" />
    <path d="M20 20V4" />
  </Glyph>
);

export const Server = (p: IconProps) => (
  <Glyph {...p}>
    <rect x="3.5" y="4" width="17" height="6.4" rx="2" />
    <rect x="3.5" y="13.6" width="17" height="6.4" rx="2" />
    <path d="M7 7.2h.01M7 16.8h.01" />
    <path d="M11 7.2h6M11 16.8h6" opacity=".55" />
  </Glyph>
);

export const Lock = (p: IconProps) => (
  <Glyph {...p}>
    <rect x="4.6" y="10.4" width="14.8" height="9.2" rx="2.6" />
    <path d="M8.2 10.4V8a3.8 3.8 0 0 1 7.6 0v2.4" />
    <path d="M12 14v2.4" />
  </Glyph>
);

export const Compass = (p: IconProps) => (
  <Glyph {...p}>
    <circle cx="12" cy="12" r="8.5" />
    <path d="m14.9 9.1-1.6 4.2-4.2 1.6 1.6-4.2 4.2-1.6Z" />
  </Glyph>
);
