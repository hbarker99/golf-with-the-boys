// Turns the sketch's island (world.js) into models for the game: everything that never
// moves becomes one mesh, and the parts that move become a few more.
import { GLTFExporter } from './GLTFExporter.js';
const T = window.THREE;
scene.updateMatrixWorld(true);
// Made by the game itself, or not needed.
const skip = new Set([sky, sea, aim, hero, shown, ...line, ...smoke, ...strollers.map((s) => s.m), ...columns, ...Object.values(bitMesh), standHole, ...FLAGS.map((f) => f.cloth)]);
const kinds = new Map();
function kind(m) {
  if (m === lava) return 'lava';
  if (m.map) { if (!kinds.has(m.map)) kinds.set(m.map, `picture${kinds.size}`); return kinds.get(m.map); }
  if (m.isMeshBasicMaterial || (m.emissiveIntensity > 0.3 && m.emissive.getHex())) return 'lit';
  return m.metalness > 0.1 ? 'metal' : 'plain';
}
const pictures = {};
function bake(root, apart = new Set()) {
  const back = root === scene ? new T.Matrix4() : root.matrixWorld.clone().invert(), out = {};
  (function walk(o) {
    if (skip.has(o) || (o !== root && apart.has(o))) return;
    if (o.isMesh) {
      const k = kind(o.material); let g = o.geometry.clone().applyMatrix4(back.clone().multiply(o.matrixWorld));
      if (g.index) g = g.toNonIndexed(); if (o.material.flatShading) g.computeVertexNormals();
      const to = (out[k] ||= { p: [], n: [], c: [], u: [] }), P = g.attributes.position, N = g.attributes.normal, C = g.attributes.color, U = g.attributes.uv, flip = o.matrixWorld.determinant() < 0;
      if (k.startsWith('picture')) pictures[k] = o.material;
      const both = o.material.side === T.DoubleSide;
      for (let side = 0; side < (both ? 2 : 1); side++) for (let i = 0; i < P.count; i++) {
        const j = side || flip ? i - (i % 3) + (2 - (i % 3)) : i, s = side ? -1 : 1;
        to.p.push(P.getX(j), P.getY(j), P.getZ(j)); to.n.push(N.getX(j) * s, N.getY(j) * s, N.getZ(j) * s);
        const c = o.material.color; // As plain colour codes, which the game is told to expect.
        const tint = new T.Color(c.r * (C ? C.getX(j) : 1), c.g * (C ? C.getY(j) : 1), c.b * (C ? C.getZ(j) : 1)).convertLinearToSRGB(); to.c.push(tint.r, tint.g, tint.b);
        if (U) to.u.push(U.getX(j), U.getY(j)); else to.u.push(0, 0);
      }
    }
    for (const c of o.children) walk(c);
  })(root);
  const node = new T.Group();
  for (const [k, v] of Object.entries(out)) {
    const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(v.p, 3)); g.setAttribute('normal', new T.Float32BufferAttribute(v.n, 3));
    let m;
    if (k.startsWith('picture')) {
      const from = pictures[k], map = from.map; g.setAttribute('uv', new T.Float32BufferAttribute(v.u.map((n, i) => (map.repeat.x !== 1 ? n * map.repeat.x : n)), 2));
      m = from.isMeshBasicMaterial ? new T.MeshBasicMaterial({ map }) : new T.MeshStandardMaterial({ map, emissiveMap: from.emissiveMap, emissive: from.emissiveMap ? '#ffffff' : '#000000', emissiveIntensity: from.emissiveMap ? 0.7 : 1, roughness: 0.85 });
      map.repeat.set(1, 1);
    } else { g.setAttribute('color', new T.Float32BufferAttribute(v.c, 3)); m = new T.MeshStandardMaterial({ vertexColors: true }); }
    m.name = k; const mesh = new T.Mesh(g, m); mesh.name = k; node.add(mesh);
  }
  return node;
}
const at = (n, name, o) => { n.name = name; if (o) { n.position.copy(o.position); n.quaternion.copy(o.quaternion); n.scale.copy(o.scale); } return n; };
const isle = new T.Group(); isle.name = 'isle';
const flags = FLAGS.map((f) => f.g), moving = new Set([crane.arm, whale, planets, ...clouds, ...flags]);
isle.add(at(bake(scene, moving), 'still'));
crane.updateMatrixWorld(true);
const arm = at(bake(crane.arm, new Set([crane.hang])), 'arm'); arm.position.setFromMatrixPosition(crane.arm.matrixWorld); arm.add(at(bake(crane.hang), 'hang', crane.hang)); isle.add(arm);
const w = at(bake(whale, new Set([whale.tail])), 'whale', whale); w.add(at(bake(whale.tail), 'tail', whale.tail)); isle.add(w);
isle.add(at(bake(planets), 'planets', planets));
clouds.forEach((c, i) => isle.add(at(bake(c), `cloud${i}`, c)));
flags.forEach((f, i) => isle.add(at(bake(f), `flag${i}`, f)));
const hats = new T.Group(); hats.name = 'hats';
for (const [name, make] of Object.entries(HATS)) {
  if (name === 'None') continue; const g = new T.Group(); make(g); g.updateMatrixWorld(true);
  const n = at(bake(g, new Set(g.whirl ? [g.whirl] : [])), name.replace(' ', '_')); if (g.whirl) n.add(at(bake(g.whirl), 'whirl', g.whirl)); hats.add(n);
}
const b64 = (buf) => { let s = ''; const b = new Uint8Array(buf); for (let i = 0; i < b.length; i += 32768) s += String.fromCharCode(...b.subarray(i, i + 32768)); return btoa(s); };
const out = {}, save = async (n, o) => { out[n] = b64(await new GLTFExporter().parseAsync(o, { binary: true })); };
await save('isle.glb', isle); await save('hats.glb', hats);
FLAGS.forEach((f, i) => {
  const c = document.createElement('canvas'); c.width = f.sign ? 384 : 768; c.height = f.sign ? 200 : 300; const x = c.getContext('2d');
  x.fillStyle = '#000'; x.fillRect(0, 0, c.width, c.height); x.fillStyle = '#fff'; x.textAlign = 'center'; x.textBaseline = 'middle';
  x.font = `${f.sign ? 108 : 132}px "Bowlby One"`; const wide = x.measureText(f.name).width; if (wide > 670) x.font = `${132 * 670 / wide | 0}px "Bowlby One"`;
  x.fillText(f.name, c.width / 2, c.height * 0.54); out[`flag${i}.png`] = c.toDataURL('image/png').split(',')[1];
});
out['dimples_height.png'] = dimples.image.toDataURL('image/png').split(',')[1];
out.road = road.getSpacedPoints(160).map((p) => p.toArray().map((n) => +n.toFixed(3)));
out.names = FLAGS.map((f) => [f.name, f.x, f.z]);
window.done = out;
