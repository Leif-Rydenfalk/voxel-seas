// Pointer-lock look + WASD / Space / Shift fly controls (stub). Writes into game.player.
export class Controls {
  constructor(canvas, game) {
    this.canvas = canvas; this.game = game; this.keys = new Set();
    addEventListener('keydown', (e) => this.keys.add(e.code));
    addEventListener('keyup', (e) => this.keys.delete(e.code));
    addEventListener('mousemove', (e) => {
      if (document.pointerLockElement !== canvas) return;
      const p = game.player; p.yaw -= e.movementX * 0.0022;
      p.pitch = Math.max(-1.55, Math.min(1.55, p.pitch - e.movementY * 0.0022));
    });
    canvas.addEventListener('click', () => { try { canvas.requestPointerLock(); } catch (e) {} });
  }
  update(dt) {
    const p = this.game.player, k = this.keys, sp = (k.has('ShiftLeft') ? 18 : 6) * dt;
    const f = (k.has('KeyW') ? 1 : 0) - (k.has('KeyS') ? 1 : 0), r = (k.has('KeyD') ? 1 : 0) - (k.has('KeyA') ? 1 : 0);
    const sy = Math.sin(p.yaw), cy = Math.cos(p.yaw);
    p.pos[0] += (-sy * f + cy * r) * sp; p.pos[2] += (-cy * f - sy * r) * sp;
    p.pos[1] += ((k.has('Space') ? 1 : 0) - (k.has('KeyC') ? 1 : 0)) * sp;
  }
}
