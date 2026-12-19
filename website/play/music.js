// SKULLRUN's music on the website. The game (scripts/music.gd) calls
// skullMusic.want("base") / want("") and this plays the track with the browser's own
// <audio> player. Godot's web export (no threads) mixes its sounds on the same thread
// that runs the game, so any slow frame made the music stutter; the browser's player
// decodes and plays on its own, so the game can't make it lag.
// The tracks are MP3s made from assets/music/*.ogg by website/web_music.py
// (music/tracks.json: name -> file). Loaded by the Web export's head include.
(function () {
  const FADE = 0.8;  // seconds, like music.gd's FADE
  let files = null;  // name -> file name, from tracks.json
  let ctx = null;    // AudioContext (iPhones/iPads ignore <audio>.volume, a gain node works)
  let unlocked = false;
  let wanted = '';   // the track the game wants ('' = silence)
  let volume = 0.35;
  let current = null;  // the slot playing the wanted track
  const resume = {};   // track -> seconds to carry on from
  const slots = [];

  fetch('music/tracks.json', { cache: 'no-cache' })
    .then((r) => r.json())
    .then((j) => { files = j; apply(); })
    .catch(() => { files = {}; });

  function makeSlot() {
    const el = new Audio();
    el.loop = true;
    el.preload = 'auto';
    const slot = { el: el, gain: null, track: '' };
    el.addEventListener('error', () => { slot.track = ''; });
    return slot;
  }
  slots.push(makeSlot(), makeSlot());

  // Fades a slot to `to` (0-1) over FADE seconds, then pauses it if it's silent.
  function fade(slot, to) {
    clearInterval(slot.timer);
    if (slot.gain) {
      const g = slot.gain.gain;
      const now = ctx.currentTime;
      g.cancelScheduledValues(now);
      g.setValueAtTime(g.value, now);
      g.linearRampToValueAtTime(to, now + FADE);
      slot.el.volume = 1;
    }
    const start = slot.gain ? slot.gain.gain.value : slot.el.volume;
    const t0 = performance.now();
    slot.timer = setInterval(() => {
      const k = Math.min(1, (performance.now() - t0) / (FADE * 1000));
      if (!slot.gain) slot.el.volume = start + (to - start) * k;
      if (k >= 1) {
        clearInterval(slot.timer);
        if (to === 0 && slot !== current) {
          if (slot.track) resume[slot.track] = slot.el.currentTime;
          slot.el.pause();
        }
      }
    }, 50);
  }

  function setLevel(slot, v) {
    if (slot.gain) {
      slot.gain.gain.cancelScheduledValues(ctx.currentTime);
      slot.gain.gain.setValueAtTime(v, ctx.currentTime);
    } else {
      slot.el.volume = v;
    }
  }

  // Makes the playing slot match `wanted`.
  function apply() {
    if (!files || !unlocked) return;
    const file = files[wanted];
    if (current && current.track === wanted && file) {
      fade(current, volume);
      return;
    }
    const old = current;
    current = null;
    if (old) fade(old, 0);
    if (!wanted || !file) return;
    const slot = slots[0] === old ? slots[1] : slots[0];
    if (slot.track && slot.track !== wanted && !slot.el.paused) resume[slot.track] = slot.el.currentTime;
    clearInterval(slot.timer);
    if (slot.track !== wanted) {
      slot.el.src = 'music/' + file;
      slot.track = wanted;
    }
    const playing = !slot.el.paused && slot.el.src.indexOf(file) >= 0;  // switched straight back
    const from = resume[wanted] || 0;
    const seek = () => {
      try { if (isFinite(slot.el.duration)) slot.el.currentTime = from % slot.el.duration; } catch (e) {}
    };
    if (playing) {
      // carry on from where it is
    } else if (slot.el.readyState >= 1) seek(); else slot.el.addEventListener('loadedmetadata', seek, { once: true });
    if (!playing) setLevel(slot, 0);
    current = slot;
    const p = slot.el.play();
    if (p) p.catch(() => {});
    fade(slot, volume);
  }

  // Browsers only let a page start sound after a tap or key press: the first one
  // unlocks both players (and the AudioContext) for good.
  const SILENCE = 'data:audio/wav;base64,UklGRiQAAABXQVZFZm10IBAAAAABAAEAQB8AAEAfAAABAAgAZGF0YQAAAAA=';
  function unlock() {
    if (unlocked) return;
    unlocked = true;
    const AC = window.AudioContext || window.webkitAudioContext;
    if (AC) {
      try {
        ctx = new AC();
        for (const slot of slots) {
          slot.gain = ctx.createGain();
          slot.gain.gain.value = 0;
          ctx.createMediaElementSource(slot.el).connect(slot.gain);
          slot.gain.connect(ctx.destination);
        }
        if (ctx.state === 'suspended') ctx.resume();
      } catch (e) {
        ctx = null;
        for (const slot of slots) slot.gain = null;
      }
    }
    for (const slot of slots) {
      if (slot.el.src) continue;
      slot.el.src = SILENCE;
      const p = slot.el.play();
      if (p) p.then(() => { if (slot.el.src === SILENCE) slot.el.pause(); }).catch(() => {});
    }
    for (const ev of ['pointerdown', 'touchend', 'keydown', 'mousedown']) {
      window.removeEventListener(ev, unlock, true);
    }
    setTimeout(apply, 0);
  }
  for (const ev of ['pointerdown', 'touchend', 'keydown', 'mousedown']) {
    window.addEventListener(ev, unlock, true);
  }

  // A hidden tab goes quiet, like the game does.
  document.addEventListener('visibilitychange', () => {
    if (!current) return;
    if (document.hidden) {
      current.el.pause();
    } else {
      if (ctx && ctx.state === 'suspended') ctx.resume();
      const p = current.el.play();
      if (p) p.catch(() => {});
    }
  });

  window.skullMusic = {
    // track: a name from tracks.json, or '' for silence. vol: 0-1.
    want: function (track, vol) {
      wanted = track || '';
      if (typeof vol === 'number') volume = vol;
      apply();
    },
    has: function (track) { return !!(files && files[track]); },
  };
})();
