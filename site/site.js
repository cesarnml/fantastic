// The fan. It spins up and down like a real one, and its wind leans on the headline.
const root = document.documentElement, still = matchMedia('(prefers-reduced-motion: reduce)');
const says = {
  cool: 'Mr. Fantastic starts early and gives full power at 70°.',
  max: 'Shake It to the MAX is full blast, 24/7. Loud.',
  burn: 'Let It Burn is Apple’s way: quiet first, cool later.',
};
const speed = { cool: 200, max: 1300, burn: 0 };  // degrees a second
const wind = document.querySelector('.wind'), blades = document.querySelector('.blades');

if (wind) {
  wind.innerHTML = wind.textContent.split(' ').map(w => `<span class="w">${[...w].map(c => `<span class="c">${c}</span>`).join('')}</span>`).join(' ');
  const letters = [...wind.querySelectorAll('.c')], sag = letters.map((_, i) => (Math.sin(i * 12.9898) * 43758.5453) % 1);
  let mode = 'cool', now = still.matches ? 0 : 200, angle = 0, last = 0, seen = true, frame = 0, lean = -1;

  const settle = () => letters.forEach((l, i) => {
    l.style.transitionDuration = '';
    l.style.transform = mode === 'burn' ? `translateY(${Math.abs(sag[i]) * .13}em) rotate(${sag[i] * 9}deg) scaleY(${1 + Math.abs(sag[i]) * .12})` : '';
  });
  const slant = () => {
    const s = Math.round((mode === 'burn' ? 0 : 5) * Math.min(1, now / 200) + 10 * Math.max(0, (now - 200) / 1100));
    if (s !== lean) wind.style.fontVariationSettings = `"slnt" ${-(lean = s)}`;
  };
  const tick = t => {
    const dt = Math.min(.05, (t - last) / 1000); last = t;
    now += (speed[mode] - now) * Math.min(1, dt * 1.6);
    if (now < 2 && !speed[mode]) now = 0;
    angle = (angle + now * dt) % 360;
    blades.setAttribute('transform', `rotate(${angle.toFixed(1)})`);
    slant();
    if (mode === 'max') letters.forEach((l, i) => {
      const g = Math.sin(t / 55 + i * 1.7) * .012 + Math.sin(t / 230 - i * .35) * .035;
      l.style.transitionDuration = '0s';
      l.style.transform = `translate(${(.03 + g).toFixed(3)}em, ${(g * .8).toFixed(3)}em) rotate(${(g * 60).toFixed(1)}deg)`;
    });
    frame = seen && !document.hidden && (now || speed[mode]) ? requestAnimationFrame(tick) : 0;
  };
  const run = () => {
    if (still.matches) { now = speed[mode]; slant(); return; }
    if (!frame && seen && !document.hidden) { last = performance.now(); frame = requestAnimationFrame(tick); }
  };
  document.querySelectorAll('[data-pick]').forEach(b => b.addEventListener('click', () => {
    mode = b.dataset.pick;
    root.dataset.on = mode;
    document.querySelectorAll('[data-pick]').forEach(o => o.setAttribute('aria-pressed', o === b));
    document.querySelector('.says').textContent = says[mode];
    document.querySelector('meta[name="theme-color"]').content = { cool: '#7fd6e8', max: '#ffc21a', burn: '#ff5414' }[mode];
    settle(); run();
  }));
  // Nothing moves while the fan is off screen.
  new IntersectionObserver(([e]) => { seen = e.isIntersecting; run(); }).observe(document.querySelector('.fan'));
  document.addEventListener('visibilitychange', run);
  run();
}

document.querySelectorAll('.copy').forEach(b => b.addEventListener('click', async () => {
  await navigator.clipboard.writeText(b.previousElementSibling.textContent);
  b.textContent = 'Copied';
  setTimeout(() => b.textContent = 'Copy', 1500);
}));
