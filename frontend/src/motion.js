// Heika requested automatic full motion; Pause remains available in the footer.
export const DEFAULT_MOTION = 'on';

export function motionSettings(preference, systemReduced, hidden) {
  const paused = preference === 'off';
  const reduced = systemReduced && preference !== 'on';
  return { paused, reduced, stopped: paused || reduced || hidden };
}

// Progressive enhancement: nothing is hidden while waiting for an observer.
export function observeReveals(root, seen, win = window) {
  if (!root || !win.IntersectionObserver) return () => {};
  const animations = new Map();
  const targets = [...root.querySelectorAll('[data-reveal]')];
  const observer = new win.IntersectionObserver((entries) => {
    for (const { target, isIntersecting } of entries) {
      if (!isIntersecting || seen.has(target)) continue;
      seen.add(target);
      observer.unobserve(target);
      if (target.contains(target.ownerDocument.activeElement)) continue;
      const quick = target.dataset.reveal === 'quick';
      try {
        const animation = target.animate?.([
          { opacity: 0, transform: `translateY(${quick ? 10 : 14}px)` },
          { opacity: 1, transform: 'translateY(0)' },
        ], {
          duration: quick ? 320 : 520,
          delay: Math.min(Number(target.dataset.delay) || 0, 240),
          easing: 'cubic-bezier(.2,.7,.2,1)',
          fill: 'backwards',
        });
        if (animation) {
          animations.set(target, animation);
          animation.onfinish = () => animations.delete(target);
        }
      } catch { /* Unsupported animation APIs leave ordinary visible content. */ }
    }
  }, { threshold: 0.08 });
  for (const target of targets) if (!seen.has(target)) observer.observe(target);
  const revealFocus = (event) => {
    for (const target of targets) {
      if (!target.contains(event.target)) continue;
      seen.add(target);
      observer.unobserve(target);
      animations.get(target)?.cancel();
      animations.delete(target);
    }
  };
  root.addEventListener('focusin', revealFocus);
  return () => {
    observer.disconnect();
    root.removeEventListener('focusin', revealFocus);
    for (const animation of animations.values()) animation.cancel();
  };
}

export function observeAmbient(element, win = window) {
  if (!element || !win.IntersectionObserver) return () => {};
  const observer = new win.IntersectionObserver(([entry]) => {
    element.dataset.moving = String(entry.isIntersecting);
  });
  observer.observe(element);
  return () => {
    observer.disconnect();
    element.dataset.moving = 'false';
  };
}
