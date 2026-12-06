import test from 'node:test';
import assert from 'node:assert/strict';
import { DEFAULT_MOTION, motionSettings, observeAmbient, observeReveals } from './motion.js';

test('fresh loads enable the requested motion without a footer click, even on reduced-motion systems', () => {
  assert.equal(DEFAULT_MOTION, 'on');
  assert.equal(motionSettings(DEFAULT_MOTION, true, false).stopped, false);
  assert.equal(motionSettings(DEFAULT_MOTION, false, false).stopped, false);
  assert.equal(motionSettings('off', true, false).stopped, true);
});

test('system reduced motion defaults to static but explicit enable can override it', () => {
  assert.equal(motionSettings('system', true, false).stopped, true);
  assert.equal(motionSettings('system', false, false).stopped, false);
  assert.deepEqual(motionSettings('on', true, false), { paused: false, reduced: false, stopped: false });
  assert.equal(motionSettings('off', true, false).stopped, true);
  assert.equal(motionSettings('off', false, false).stopped, true);
  assert.equal(motionSettings('on', true, true).stopped, true);
  assert.equal(motionSettings('on', false, true).stopped, true);
});

function fixture() {
  const observers = [];
  const win = { IntersectionObserver: class {
    constructor(callback) { this.callback = callback; this.targets = new Set(); observers.push(this); }
    observe(target) { this.targets.add(target); }
    unobserve(target) { this.targets.delete(target); }
    disconnect() { this.targets.clear(); this.disconnected = true; }
    emit(target, isIntersecting = true) { this.callback([{ target, isIntersecting }]); }
  } };
  const animations = [];
  const child = {};
  const target = {
    dataset: { reveal: '', delay: '70' },
    ownerDocument: { activeElement: null },
    contains: (node) => node === child,
    animate(frames, options) {
      const animation = { frames, options, cancel() { this.cancelled = true; } };
      animations.push(animation);
      return animation;
    },
  };
  const listeners = new Map();
  const root = {
    querySelectorAll: () => [target],
    addEventListener: (name, fn) => listeners.set(name, fn),
    removeEventListener: (name) => listeners.delete(name),
  };
  return { win, observers, target, root, child, listeners, animations };
}

test('reveal only runs once per element, including observer recreation after pause', () => {
  const f = fixture();
  const seen = new WeakSet();
  const cleanup = observeReveals(f.root, seen, f.win);
  const observer = f.observers[0];
  observer.emit(f.target, false);
  assert.equal(f.animations.length, 0);
  observer.emit(f.target);
  observer.emit(f.target);
  assert.equal(f.animations.length, 1);
  assert.equal(f.animations[0].options.duration, 520);
  assert.equal(f.animations[0].options.delay, 70);
  assert.equal(f.animations[0].options.fill, 'backwards');
  cleanup();
  assert.equal(f.animations[0].cancelled, true);
  const cleanupAgain = observeReveals(f.root, seen, f.win);
  assert.equal(f.observers[1].targets.size, 0);
  cleanupAgain();
});

test('dashboard reveal is short and does not animate again when content changes', () => {
  const f = fixture();
  f.target.dataset.reveal = 'quick';
  const cleanup = observeReveals(f.root, new WeakSet(), f.win);
  f.observers[0].emit(f.target);
  assert.equal(f.animations[0].options.duration, 320);
  f.target.textContent = 'New Live snapshot';
  f.observers[0].emit(f.target);
  assert.equal(f.animations.length, 1);
  f.animations[0].onfinish();
  cleanup();
  assert.equal(f.animations[0].cancelled, undefined);
});

test('keyboard focus cancels an entrance and prevents a pending entrance', () => {
  const f = fixture();
  const cleanup = observeReveals(f.root, new WeakSet(), f.win);
  f.observers[0].emit(f.target);
  f.listeners.get('focusin')({ target: f.child });
  assert.equal(f.animations[0].cancelled, true);
  cleanup();
  assert.equal(f.listeners.size, 0);
  f.target.ownerDocument.activeElement = f.child;
  const cleanupAgain = observeReveals(f.root, new WeakSet(), f.win);
  f.observers[1].emit(f.target);
  assert.equal(f.animations.length, 1);
  cleanupAgain();
});

test('missing observer or animation support leaves content untouched', () => {
  const f = fixture();
  observeReveals(f.root, new WeakSet(), {})();
  assert.equal(f.observers.length, 0);
  delete f.target.animate;
  const cleanup = observeReveals(f.root, new WeakSet(), f.win);
  assert.doesNotThrow(() => f.observers[0].emit(f.target));
  assert.equal(f.target.style, undefined);
  cleanup();
});

test('failed animation setup does not hide content or leak observers', () => {
  const f = fixture();
  f.target.animate = () => { throw new Error('Unsupported animation'); };
  const cleanup = observeReveals(f.root, new WeakSet(), f.win);
  assert.doesNotThrow(() => f.observers[0].emit(f.target));
  assert.equal(f.target.style, undefined);
  cleanup();
  assert.equal(f.observers[0].disconnected, true);
});

test('ambient motion pauses off-screen and when preference/visibility cleanup runs', () => {
  const f = fixture();
  f.target.dataset.moving = 'false';
  const cleanup = observeAmbient(f.target, f.win);
  f.observers[0].emit(f.target);
  assert.equal(f.target.dataset.moving, 'true');
  f.observers[0].emit(f.target, false);
  assert.equal(f.target.dataset.moving, 'false');
  f.observers[0].emit(f.target);
  cleanup();
  assert.equal(f.target.dataset.moving, 'false');
  assert.equal(f.observers[0].disconnected, true);
  observeAmbient(f.target, {})();
  assert.equal(f.target.dataset.moving, 'false');
});
