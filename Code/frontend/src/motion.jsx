import React, { createContext, useContext, useEffect, useRef, useState } from "react";
import { DEFAULT_MOTION, motionSettings, observeAmbient, observeReveals } from "./motion.js";

const MotionContext = createContext({ stopped: true, paused: false, reduced: false });

export function MotionProvider({ children }) {
  const [preference, setPreference] = useState(DEFAULT_MOTION);
  const [systemReduced, setReduced] = useState(false);
  const [hidden, setHidden] = useState(true);
  const settings = motionSettings(preference, systemReduced, hidden);
  useEffect(() => {
    // Keep CSS and native animations on the same explicit preference.
    document.documentElement.dataset.motionOverride = String(preference === 'on');
    return () => { delete document.documentElement.dataset.motionOverride; };
  }, [preference]);
  useEffect(() => {
    const preference = window.matchMedia?.('(prefers-reduced-motion: reduce)');
    const updatePreference = () => setReduced(preference?.matches ?? false);
    const updateVisibility = () => setHidden(document.hidden);
    updatePreference();
    updateVisibility();
    preference?.addEventListener?.('change', updatePreference);
    document.addEventListener('visibilitychange', updateVisibility);
    return () => {
      preference?.removeEventListener?.('change', updatePreference);
      document.removeEventListener('visibilitychange', updateVisibility);
    };
  }, []);
  return (
    <MotionContext.Provider value={{ ...settings, setPreference }}>
      <div className="motion-scope" data-motion-stopped={settings.stopped}>
        {children}
      </div>
    </MotionContext.Provider>
  );
}

export function MotionControl() {
  const { paused, reduced, setPreference } = useContext(MotionContext);
  return (
    <button className="motion-control" type="button" aria-pressed={paused || reduced}
      title={reduced ? 'Your system requests reduced motion. Enable animations for this visit.' : undefined}
      disabled={!setPreference} onClick={() => setPreference(paused || reduced ? 'on' : 'off')}>
      {paused ? 'Resume visual motion' : reduced ? 'Enable visual motion' : 'Pause visual motion'}
    </button>
  );
}

export function useReveal(pageKey) {
  const ref = useRef(null);
  const seen = useRef(new WeakSet());
  const { stopped } = useContext(MotionContext);
  useEffect(() => {
    if (stopped) return;
    return observeReveals(ref.current, seen.current);
  }, [stopped, pageKey]);
  return ref;
}

export function useAmbient() {
  const ref = useRef(null);
  const { stopped } = useContext(MotionContext);
  useEffect(() => {
    if (stopped) return;
    return observeAmbient(ref.current);
  }, [stopped]);
  return ref;
}
