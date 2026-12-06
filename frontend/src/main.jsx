import React, { useCallback, useEffect, useReducer, useRef, useState } from "react";
import { createRoot } from "react-dom/client";
import {
  BrowserRouter,
  Link,
  NavLink,
  Route,
  Routes,
  useLocation,
  useNavigate,
} from "react-router-dom";
import {
  WagmiProvider,
  useConnection,
  useConnect,
  useConnectors,
  useDisconnect,
} from "wagmi";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { DEMO_TIMING, demoReducer, initialState, isRunning } from "./demo.js";
import { walletConfig } from "./wallet.js";
import { Footer, Icon, Logo, WalletLogo } from "./ui.jsx";
import Dashboard from "./Dashboard.jsx";
import { Docs, Home, NotFound } from "./Pages.jsx";
import "./styles.css";
import "./pages.css";
import "./motion.css";
import { MotionProvider } from "./motion.jsx";

const queryClient = new QueryClient();

export function WalletDropdown({ open, onClose, anchorRef }) {
  const ref = useRef(null);
  const connection = useConnection();
  const connect = useConnect();
  const disconnect = useDisconnect();
  const connectors = useConnectors();
  const [available, setAvailable] = useState([]);
  const [checking, setChecking] = useState(true);

  useEffect(() => {
    if (!open) return;
    ref.current?.querySelector("button")?.focus();
    const dismissOutside = (event) => {
      if (!anchorRef.current?.contains(event.target)) onClose();
    };
    const escape = (event) => {
      if (event.key === "Escape") {
        event.preventDefault();
        onClose();
        anchorRef.current?.querySelector(".wallet-button")?.focus();
      }
    };
    document.addEventListener("pointerdown", dismissOutside);
    document.addEventListener("focusin", dismissOutside);
    document.addEventListener("keydown", escape);
    return () => {
      document.removeEventListener("pointerdown", dismissOutside);
      document.removeEventListener("focusin", dismissOutside);
      document.removeEventListener("keydown", escape);
    };
  }, [open, onClose, anchorRef]);
  useEffect(() => {
    if (!open) return;
    let cancelled = false;
    setChecking(true);
    Promise.all(
      connectors.map(async (connector) => {
        try {
          return (await connector.getProvider()) ? connector : null;
        } catch {
          return null;
        }
      }),
    ).then((result) => {
      if (!cancelled) {
        // Prefer named EIP-6963 wallets over a duplicate generic injected entry.
        const found = result.filter(Boolean);
        setAvailable(
          found.length > 1
            ? found.filter((item) => item.id !== "injected")
            : found,
        );
        setChecking(false);
      }
    });
    return () => {
      cancelled = true;
    };
  }, [connectors, open]);

  const closeAndFocus = () => {
    onClose();
    anchorRef.current?.querySelector(".wallet-button")?.focus();
  };
  if (!open) return null;
  return (
    <div
      ref={ref}
      id="wallet-dropdown"
      className="wallet-dropdown"
      role="dialog"
      aria-modal="false"
      aria-labelledby="wallet-title"
      aria-describedby="wallet-description"
    >
      <div className="wallet-dropdown-content">
        <button
          className="dialog-close"
          aria-label="Close wallet dropdown"
          onClick={closeAndFocus}
        >
          <Icon name="close" size={20} />
        </button>
        <span className="eyebrow">WALLET</span>
        <h2 id="wallet-title">
          {connection.isConnected
            ? "Your wallet"
            : "Connect a wallet"}
        </h2>
        <p id="wallet-description">
          Read-only access. No signatures or transactions.
        </p>
        {connection.isConnected ? (
          <>
            <div className="wallet-details">
              <strong className="connected-wallet-name"><WalletLogo connector={connection.connector} />{connection.connector?.name}</strong>
              <code>{connection.address}</code>
              <span>
                {connection.chain?.name ?? `Chain ${connection.chainId}`}
              </span>
            </div>
            <button
              className="secondary-button"
              onClick={() =>
                disconnect.mutate(undefined, { onSuccess: closeAndFocus })
              }
            >
              Disconnect wallet
            </button>
          </>
        ) : (
          <div className="wallet-options">
            {checking ? (
              <p role="status">Looking for installed wallets…</p>
            ) : available.length ? (
              available.map((connector) => (
                <button
                  className="wallet-option"
                  key={connector.uid}
                  disabled={connect.isPending}
                  onClick={() => {
                    connect.reset();
                    connect.mutate({ connector }, { onSuccess: closeAndFocus });
                  }}
                >
                  <WalletLogo connector={connector} />
                  {connector.name}
                  <Icon name="arrow" size={15} />
                </button>
              ))
            ) : (
              <p>
                No wallet detected. Enable a browser wallet, then reopen this dropdown. Demo works without one.
              </p>
            )}
            {connect.isPending && (
              <p role="status">Approve the connection in your wallet…</p>
            )}
            {connect.error && (
              <p className="wallet-error" role="alert">
                Connection failed or was declined. Unlock your wallet and try
                again.
              </p>
            )}
          </div>
        )}
      </div>
    </div>
  );
}

function RouteEffects() {
  const { pathname, hash } = useLocation();
  const first = useRef(true);
  useEffect(() => {
    document.title = `${pathname === "/" ? "Autonomous position protection" : pathname === "/docs" ? "Docs" : pathname === "/dashboard" ? "Dashboard" : "Page not found"} · Retive`;
    if (hash) {
      document.getElementById(hash.slice(1))?.scrollIntoView();
    } else {
      window.scrollTo(0, 0);
      if (!first.current)
        document.getElementById("main-content")?.focus({ preventScroll: true });
    }
    first.current = false;
  }, [pathname, hash]);
  return null;
}

export const isNavbarCompact = (scrollY) => scrollY > 64;

export function App() {
  const [compactNavbar, setCompactNavbar] = useState(false);
  const headerRef = useRef(null);
  useEffect(() => {
    let wasCompact = false;
    const updateNavbar = () => {
      const compact = isNavbarCompact(window.scrollY);
      if (compact === wasCompact) return;
      wasCompact = compact;
      // Do not leave keyboard focus inside controls that are about to hide.
      if (compact && headerRef.current?.querySelector(".brand-group:focus-within, .mode-selector:focus-within")) {
        headerRef.current.querySelector('.nav-tabs a[aria-current="page"]')?.focus({ preventScroll: true });
      }
      setCompactNavbar(compact);
    };
    updateNavbar();
    window.addEventListener("scroll", updateNavbar, { passive: true });
    return () => window.removeEventListener("scroll", updateNavbar);
  }, []);
  const [state, dispatch] = useReducer(demoReducer, initialState);
  const [mode, setMode] = useState("demo");
  const [walletOpen, setWalletOpen] = useState(false);
  const walletAnchor = useRef(null);
  const closeWallet = useCallback(() => setWalletOpen(false), []);
  const connection = useConnection();
  const { pathname } = useLocation();
  const navigate = useNavigate();
  useEffect(() => {
    if (mode !== "demo" || !isRunning(state.phase)) return;
    const delay = {
      dropped: DEMO_TIMING.detected,
      detected: DEMO_TIMING.requested - DEMO_TIMING.detected,
      requested: DEMO_TIMING.callback,
    }[state.phase];
    const timer = window.setTimeout(() => dispatch({ type: "advance" }), delay);
    return () => window.clearTimeout(timer);
  }, [state.phase, state.callbacks, mode]);

  function chooseMode(next) {
    if (next !== mode) dispatch({ type: "reset" });
    setMode(next);
    if (pathname !== "/dashboard") navigate("/dashboard");
    if (next === "live" && !connection.isConnected) setWalletOpen(true);
  }

  return (
    <MotionProvider>
      <RouteEffects />
      <a className="skip-link" href="#main-content">
        Skip to content
      </a>
      <div className={`navbar-shell${compactNavbar ? " is-compact" : ""}`}>
      <header className="topbar app-topbar" ref={headerRef}>
        <div className="brand-group">
          <Link className="brand-link" to="/" aria-label="Retive home">
            <Logo />
          </Link>
        </div>
        <nav className="nav-tabs" aria-label="Main navigation">
          <NavLink to="/" end>
            Home
          </NavLink>
          <NavLink to="/dashboard">Dashboard</NavLink>
          <NavLink to="/docs">Docs</NavLink>
        </nav>
        <div className="navbar-actions">
          <div
            className="mode-selector"
            aria-label="Dashboard mode"
            role="group"
          >
            <button
              aria-pressed={mode === "demo"}
              onClick={() => chooseMode("demo")}
            >
              Demo
            </button>
            <button
              aria-pressed={mode === "live"}
              onClick={() => chooseMode("live")}
            >
              Live
            </button>
          </div>
          <div className="wallet-anchor" ref={walletAnchor}>
          <button className="wallet-button" aria-expanded={walletOpen} aria-controls={walletOpen ? "wallet-dropdown" : undefined} aria-haspopup="dialog" onClick={() => setWalletOpen((open) => !open)}>
            <Icon name="wallet" size={16} />
            <span className="wallet-button-label">{connection.isConnected
              ? `${connection.address.slice(0, 6)}…${connection.address.slice(-4)}`
              : connection.status === "reconnecting"
                ? "Reconnecting…"
                : "Connect wallet"}</span>
            <Icon name="chevron" size={14} />
          </button>
          <WalletDropdown open={walletOpen} onClose={closeWallet} anchorRef={walletAnchor} />
          </div>
        </div>
      </header>
      </div>
      <Routes>
        <Route
          path="/"
          element={<Home startDemo={() => chooseMode("demo")} />}
        />
        <Route
          path="/dashboard"
          element={
            <Dashboard
              mode={mode}
              state={state}
              dispatch={dispatch}
            />
          }
        />
        <Route path="/docs" element={<Docs />} />
        <Route path="*" element={<NotFound />} />
      </Routes>
      <Footer />
    </MotionProvider>
  );
}

if (typeof document !== "undefined") createRoot(document.getElementById("root")).render(
  <React.StrictMode>
    <WagmiProvider config={walletConfig}>
      <QueryClientProvider client={queryClient}>
        <BrowserRouter>
          <App />
        </BrowserRouter>
      </QueryClientProvider>
    </WagmiProvider>
  </React.StrictMode>,
);
