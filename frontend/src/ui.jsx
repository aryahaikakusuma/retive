import React, { useId, useState } from "react";
import { Link } from "react-router-dom";
import { MotionControl, useAmbient } from "./motion.jsx";

export function Icon({ name, size = 18, ...props }) {
  const paths = {
    bolt: <path d="m13 2-9 12h7l-1 8 10-13h-7l1-7Z" />,
    arrow: <path d="M5 12h14m-5-5 5 5-5 5" />,
    external: (
      <>
        <path d="M14 4h6v6m0-6L10 14" />
        <path d="M10 4H5a1 1 0 0 0-1 1v14a1 1 0 0 0 1 1h14a1 1 0 0 0 1-1v-5" />
      </>
    ),
    shield: (
      <>
        <path d="m12 3 8 3v6c0 5-8 9-8 9s-8-4-8-9V6l8-3Z" />
        <path d="m8.5 12 2.5 2.5 4.5-5" />
      </>
    ),
    wallet: (
      <>
        <path d="M20 8V6a2 2 0 0 0-2-2H6a3 3 0 0 0 0 6h14v10H6a3 3 0 0 1-3-3V7" />
        <path d="M20 12h-5v4h5m-3-2h.01" />
      </>
    ),
    chevron: <path d="m8 10 4 4 4-4" />,
    check: <path d="m5 12 4 4L19 6" />,
    clock: (
      <>
        <circle cx="12" cy="12" r="9" />
        <path d="M12 7v5l3 2" />
      </>
    ),
    reset: <path d="M3 10a9 9 0 1 1 2 8M3 4v6h6" />,
    close: <path d="m6 6 12 12M6 18 18 6" />,
    info: (
      <>
        <circle cx="12" cy="12" r="9" />
        <path d="M12 11v6m0-10v.01" />
      </>
    ),
    activity: <path d="M2 12h5l3-8 4 16 3-8h5" />,
    pause: <path d="M8 5v14M16 5v14" />,
  };
  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth="1.5"
      strokeLinecap="round"
      strokeLinejoin="round"
      aria-hidden="true"
      {...props}
    >
      {paths[name]}
    </svg>
  );
}

export function Logo({ small = false, iconOnly = false }) {
  return (
    <img
      className={`retive-logo ${small ? "retive-logo-small" : ""} ${iconOnly ? "retive-logo-mark" : ""}`}
      src={`/brands/retive-${iconOnly ? "mark" : "full"}.png`}
      alt="Retive"
      width={iconOnly ? 325 : 827}
      height={iconOnly ? 325 : 292}
    />
  );
}

export function Brand({ name, decorative = false }) {
  return (
    <img
      className={`brand-asset brand-${name}`}
      src={`/brands/${name}.svg`}
      alt={
        decorative
          ? ""
          : {
              reactive: "Reactive Network",
              base: "Base",
              ethereum: "Ethereum",
            }[name]
      }
    />
  );
}

export function Silk() {
  const id = useId().replace(/:/g, "");
  const ambientRef = useAmbient();
  return (
    <div className="silk ambient-motion" aria-hidden="true" ref={ambientRef} data-moving="false">
      <div className="silk-orb silk-orb-one" />
      <div className="silk-orb silk-orb-two" />
      <svg
        className="silk-folds"
        viewBox="0 0 1000 500"
        preserveAspectRatio="xMidYMid slice"
      >
        <defs>
          <linearGradient id={`${id}-fold`} x1="0" y1="0" x2="1" y2=".8">
            <stop stopColor="#03143a" />
            <stop offset=".42" stopColor="#225bc8" />
            <stop offset=".58" stopColor="#80b1ff" stopOpacity=".75" />
            <stop offset=".67" stopColor="#2358b4" />
            <stop offset="1" stopColor="#061535" />
          </linearGradient>
          <linearGradient id={`${id}-edge`}>
            <stop stopColor="#599dff" stopOpacity="0" />
            <stop offset=".6" stopColor="#8fc1ff" stopOpacity=".55" />
            <stop offset="1" stopColor="#3578ee" stopOpacity="0" />
          </linearGradient>
          <filter id={`${id}-soft`}>
            <feGaussianBlur stdDeviation="6" />
          </filter>
        </defs>
        <g className="silk-flow silk-flow-front" filter={`url(#${id}-soft)`}>
          <path
            d="M-230 410C130 490 250 520 434 279S703 2 1160-90L1100 225C706 49 662 102 515 352S153 636-190 540Z"
            fill={`url(#${id}-fold)`}
          />
          <path
            d="M-100 365C231 578 365 427 488 245S772 11 1100 18"
            stroke={`url(#${id}-edge)`}
            strokeWidth="3"
          />
        </g>
        <g className="silk-flow silk-flow-back" filter={`url(#${id}-soft)`}>
          <path
            d="M-130 20C181 235 196 442 534 418S866 220 1140 399L1160 570C822 317 735 506 427 483S99 251-130 20Z"
            fill={`url(#${id}-fold)`}
            opacity=".5"
          />
        </g>
      </svg>
      <div className="silk-vignette" />
    </div>
  );
}

// EIP-6963 connectors supply the wallet's own artwork; never invent a brand mark.
export function WalletLogo({ connector }) {
  const [failedIcon, setFailedIcon] = useState(null);
  const icon = connector?.icon;
  return icon && failedIcon !== icon ? (
    <img className="wallet-logo" src={icon} alt="" width="32" height="32" onError={() => setFailedIcon(icon)} />
  ) : (
    <span className="wallet-logo wallet-logo-fallback" aria-hidden="true"><Icon name="wallet" size={20} /></span>
  );
}

export function Footer() {
  return (
    <footer className="site-footer">
      <div className="footer-identity">
        <Link to="/" aria-label="Retive home">
          <Logo />
        </Link>
        <p>Less watching. More living.</p>
        <MotionControl />
      </div>
      <nav aria-label="Footer navigation">
        <Link to="/">Home</Link>
        <Link to="/dashboard">Dashboard</Link>
        <Link to="/docs">Docs</Link>
      </nav>
      <div className="footer-networks">
        <span>
          Powered by <Brand name="reactive" />
        </span>
        <span className="footer-network-badge">
          <Brand name="base" decorative /> Base Sepolia <small>Testnet</small>
        </span>
        <a
          className="footer-hackathon"
          href="https://dorahacks.io/hackathon/reactive-omni-buildathon"
          target="_blank"
          rel="noreferrer"
        >
          <img src="/brands/dorahacks.svg" alt="DoraHacks" width="28" height="28" />
          Reactive Omni Buildathon
        </a>
      </div>
      <p className="footer-disclaimer">
        Testnet · Base Sepolia + Reactive Lasna · Unaudited. Not production protection.
      </p>
    </footer>
  );
}
