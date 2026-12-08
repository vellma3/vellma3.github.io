<!DOCTYPE html>
<html lang="zh">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no">
<title>茶餐厅接接乐 | Dim Sum Catch</title>
<style>
  * { box-sizing: border-box; margin: 0; padding: 0; }
  html, body { height: 100%; }
  body {
    background: #2f5d50;
    font-family: -apple-system, "PingFang SC", "Microsoft YaHei", "Helvetica Neue", sans-serif;
    display: flex; justify-content: center; align-items: center;
    overflow: hidden; touch-action: none;
    user-select: none; -webkit-user-select: none;
  }
  #wrap {
    position: relative; width: 100%; max-width: 480px;
    height: 100%; max-height: 820px;
    box-shadow: 0 0 40px rgba(0,0,0,.35);
  }
  canvas { display: block; width: 100%; height: 100%; touch-action: none; }
  .overlay {
    position: absolute; inset: 0;
    display: flex; flex-direction: column; justify-content: center; align-items: center;
    text-align: center; padding: 24px;
    background: rgba(255, 248, 236, .94);
    color: #3b2a1a;
  }
  .hidden { display: none; }
  .sign {
    background: #b3261e; color: #ffe9a8;
    border: 4px solid #ffe9a8; outline: 4px solid #b3261e;
    padding: 12px 22px; border-radius: 6px; margin-bottom: 22px;
  }
  .sign h1 { font-size: 34px; letter-spacing: 4px; }
  .sign p { font-size: 14px; letter-spacing: 2px; margin-top: 4px; }
  .rules { font-size: 16px; line-height: 1.9; margin-bottom: 24px; }
  .rules b { color: #b3261e; }
  button {
    font: inherit; font-size: 20px; font-weight: bold;
    background: #b3261e; color: #fff; border: none;
    padding: 14px 44px; border-radius: 999px; cursor: pointer;
    box-shadow: 0 5px 0 #7a1712;
  }
  button:active { transform: translateY(3px); box-shadow: 0 2px 0 #7a1712; }
  .big { font-size: 64px; font-weight: 800; color: #b3261e; margin: 6px 0; }
  .muted { color: #8a7560; font-size: 15px; margin-bottom: 22px; }
  .record { color: #d48a00; font-weight: bold; margin-bottom: 8px; min-height: 1.4em; }
</style>
</head>
<body>
<div id="wrap">
  <canvas id="game"></canvas>

  <div id="startScreen" class="overlay">
    <div class="sign">
      <h1>茶餐厅接接乐</h1>
      <p>DIM SUM CATCH</p>
    </div>
    <div class="rules">
      左右移动托盘，接住掉下来的点心<br>
      🥟 🍞 🥧 +1　🧋 +2　🥮 <b>+5</b><br>
      接到 💣 或漏掉点心都会 <b>扣一颗 ❤️</b><br>
      <span style="font-size:14px;color:#8a7560">手机：手指拖动　电脑：鼠标 / ← → 键</span>
    </div>
    <button id="startBtn">开工！Start</button>
  </div>

  <div id="overScreen" class="overlay hidden">
    <div style="font-size:22px;font-weight:bold">收工啦！Game Over</div>
    <div class="big" id="finalScore">0</div>
    <div class="record" id="recordMsg"></div>
    <div class="muted" id="bestMsg">最高分 Best: 0</div>
    <button id="againBtn">再嚟一次 Again</button>
  </div>
</div>

<script>
(function () {
  const canvas = document.getElementById('game');
  const ctx = canvas.getContext('2d');
  const wrap = document.getElementById('wrap');
  const startScreen = document.getElementById('startScreen');
  const overScreen = document.getElementById('overScreen');

  const FOODS = [
    { e: '🥟', p: 1, w: 3 },
    { e: '🍞', p: 1, w: 3 },
    { e: '🥧', p: 1, w: 3 },
    { e: '🧋', p: 2, w: 2 },
  ];
  const GOLD = { e: '🥮', p: 5 };
  const BOMB = { e: '💣', bad: true };

  let W = 0, H = 0;
  const player = { x: 200, y: 0, w: 84 };
  let items = [], popups = [];
  let score = 0, lives = 3, best = 0;
  let state = 'start';
  let spawnTimer = 0, shake = 0, elapsed = 0;
  let targetX = null;
  const keys = {};

  try { best = parseInt(localStorage.getItem('dimsum-best') || '0', 10) || 0; } catch (e) {}

  function resize() {
    const dpr = window.devicePixelRatio || 1;
    W = wrap.clientWidth; H = wrap.clientHeight;
    canvas.width = Math.round(W * dpr); canvas.height = Math.round(H * dpr);
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    player.y = H - 90;
    player.x = clamp(player.x, player.w / 2, W - player.w / 2);
  }
  function clamp(v, a, b) { return Math.max(a, Math.min(b, v)); }

  function pickFood() {
    const total = FOODS.reduce((s, f) => s + f.w, 0);
    let r = Math.random() * total;
    for (const f of FOODS) { if ((r -= f.w) < 0) return f; }
    return FOODS[0];
  }

  function spawn() {
    const bombChance = Math.min(0.33, 0.14 + score / 400);
    const r = Math.random();
    const kind = r < bombChance ? BOMB : (r < bombChance + 0.05 ? GOLD : pickFood());
    const speed = Math.min(520, 160 + score * 3) * (0.85 + Math.random() * 0.3);
    items.push({ kind, x: 30 + Math.random() * (W - 60), y: -30, vy: speed, rot: Math.random() * 6, spin: (Math.random() - 0.5) * 3 });
  }

  function addPopup(text, x, y, color) {
    popups.push({ text, x, y, color, t: 0 });
  }

  function startGame() {
    items = []; popups = [];
    score = 0; lives = 3; spawnTimer = 0.4; elapsed = 0; shake = 0;
    player.x = W / 2; targetX = null;
    state = 'play';
    startScreen.classList.add('hidden');
    overScreen.classList.add('hidden');
  }

  function endGame() {
    state = 'over';
    let isRecord = false;
    if (score > best) {
      best = score; isRecord = score > 0;
      try { localStorage.setItem('dimsum-best', String(best)); } catch (e) {}
    }
    document.getElementById('finalScore').textContent = score;
    document.getElementById('recordMsg').textContent = isRecord ? '🎉 新纪录！New Record!' : '';
    document.getElementById('bestMsg').textContent = '最高分 Best: ' + best;
    setTimeout(() => overScreen.classList.remove('hidden'), 450);
  }

  function update(dt) {
    elapsed += dt;
    // movement
    const speed = 480;
    if (keys.left) { player.x -= speed * dt; targetX = null; }
    if (keys.right) { player.x += speed * dt; targetX = null; }
    if (targetX !== null) player.x += (targetX - player.x) * Math.min(1, dt * 18);
    player.x = clamp(player.x, player.w / 2, W - player.w / 2);

    // spawning
    spawnTimer -= dt;
    if (spawnTimer <= 0) {
      spawn();
      spawnTimer = Math.max(0.35, 0.95 - score * 0.008) * (0.8 + Math.random() * 0.4);
    }

    // items
    for (let i = items.length - 1; i >= 0; i--) {
      const it = items[i];
      it.y += it.vy * dt;
      it.rot += it.spin * dt;
      const caught = it.y > player.y - 34 && it.y < player.y + 14 && Math.abs(it.x - player.x) < player.w / 2 + 8;
      if (caught) {
        items.splice(i, 1);
        if (it.kind.bad) {
          lives--; shake = 0.35;
          addPopup('💥 -❤️', it.x, player.y - 40, '#b3261e');
        } else {
          score += it.kind.p;
          addPopup('+' + it.kind.p, it.x, player.y - 40, it.kind === GOLD ? '#d48a00' : '#2f7d4f');
        }
      } else if (it.y > H + 30) {
        items.splice(i, 1);
        if (!it.kind.bad) {
          lives--; shake = 0.2;
          addPopup('漏咗! -❤️', clamp(it.x, 50, W - 50), H - 30, '#b3261e');
        }
      }
    }

    for (let i = popups.length - 1; i >= 0; i--) {
      popups[i].t += dt;
      if (popups[i].t > 0.9) popups.splice(i, 1);
    }
    if (shake > 0) shake -= dt;
    if (lives <= 0) { lives = 0; endGame(); }
  }

  function drawBackground() {
    // wall
    const g = ctx.createLinearGradient(0, 0, 0, H);
    g.addColorStop(0, '#fff8ec'); g.addColorStop(1, '#f3e2c4');
    ctx.fillStyle = g; ctx.fillRect(0, 0, W, H);
    // red stripe like a cha chaan teng wall
    ctx.fillStyle = '#b3261e'; ctx.fillRect(0, 74, W, 6);
    ctx.fillStyle = '#e8c97a'; ctx.fillRect(0, 80, W, 3);
    // mosaic floor
    const floorY = H - 46, size = 16;
    for (let y = floorY; y < H; y += size) {
      for (let x = 0; x < W; x += size) {
        const odd = ((x / size) + Math.floor((y - floorY) / size)) % 2;
        ctx.fillStyle = odd ? '#2f7d6a' : '#f4f1e6';
        ctx.fillRect(x, y, size, size);
      }
    }
  }

  function drawHUD() {
    ctx.textBaseline = 'middle';
    ctx.textAlign = 'left';
    ctx.fillStyle = '#3b2a1a';
    ctx.font = 'bold 30px -apple-system, "PingFang SC", sans-serif';
    ctx.fillText(score, 18, 32);
    ctx.font = '13px -apple-system, "PingFang SC", sans-serif';
    ctx.fillStyle = '#8a7560';
    ctx.fillText('分数 · Best ' + best, 18, 58);
    ctx.textAlign = 'right';
    ctx.font = '24px sans-serif';
    let hearts = '';
    for (let i = 0; i < 3; i++) hearts += i < lives ? '❤️' : '🤍';
    ctx.fillText(hearts, W - 14, 34);
  }

  function drawPlayer() {
    const x = player.x, y = player.y, w = player.w;
    // tray
    ctx.fillStyle = '#7a4a24';
    roundRect(x - w / 2, y - 6, w, 14, 7); ctx.fill();
    ctx.fillStyle = '#a8693a';
    roundRect(x - w / 2 + 4, y - 6, w - 8, 6, 3); ctx.fill();
    // waiter
    ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
    ctx.font = '40px sans-serif';
    ctx.fillText('🧑‍🍳', x, y + 34);
  }

  function roundRect(x, y, w, h, r) {
    ctx.beginPath();
    ctx.moveTo(x + r, y);
    ctx.arcTo(x + w, y, x + w, y + h, r);
    ctx.arcTo(x + w, y + h, x, y + h, r);
    ctx.arcTo(x, y + h, x, y, r);
    ctx.arcTo(x, y, x + w, y, r);
    ctx.closePath();
  }

  function draw() {
    ctx.save();
    if (shake > 0) ctx.translate((Math.random() - 0.5) * 12, (Math.random() - 0.5) * 12);
    drawBackground();

    ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
    for (const it of items) {
      ctx.save();
      ctx.translate(it.x, it.y);
      ctx.rotate(Math.sin(it.rot) * 0.4);
      ctx.font = (it.kind === GOLD ? 44 : 38) + 'px sans-serif';
      ctx.fillText(it.kind.e, 0, 0);
      ctx.restore();
    }

    drawPlayer();

    for (const p of popups) {
      ctx.globalAlpha = 1 - p.t / 0.9;
      ctx.fillStyle = p.color;
      ctx.font = 'bold 22px -apple-system, "PingFang SC", sans-serif';
      ctx.fillText(p.text, p.x, p.y - p.t * 50);
    }
    ctx.globalAlpha = 1;
    ctx.restore();

    drawHUD();
  }

  let last = performance.now();
  function loop(now) {
    const dt = Math.min(0.05, (now - last) / 1000);
    last = now;
    if (state === 'play') update(dt);
    draw();
    requestAnimationFrame(loop);
  }

  // controls
  function setTarget(e) {
    const rect = canvas.getBoundingClientRect();
    targetX = (e.clientX - rect.left) * (W / rect.width);
  }
  canvas.addEventListener('pointerdown', setTarget);
  canvas.addEventListener('pointermove', e => {
    if (e.pointerType === 'mouse' || e.buttons > 0 || e.pointerType === 'touch') setTarget(e);
  });
  window.addEventListener('keydown', e => {
    if (e.key === 'ArrowLeft' || e.key === 'a' || e.key === 'A') keys.left = true;
    if (e.key === 'ArrowRight' || e.key === 'd' || e.key === 'D') keys.right = true;
    if ((e.key === ' ' || e.key === 'Enter') && state !== 'play') { e.preventDefault(); startGame(); }
  });
  window.addEventListener('keyup', e => {
    if (e.key === 'ArrowLeft' || e.key === 'a' || e.key === 'A') keys.left = false;
    if (e.key === 'ArrowRight' || e.key === 'd' || e.key === 'D') keys.right = false;
  });
  document.getElementById('startBtn').addEventListener('click', startGame);
  document.getElementById('againBtn').addEventListener('click', startGame);
  window.addEventListener('resize', resize);
  document.addEventListener('visibilitychange', () => { last = performance.now(); });

  resize();
  player.x = W / 2;
  requestAnimationFrame(loop);
})();
</script>
</body>
</html>
