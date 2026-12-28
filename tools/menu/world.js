// The 3D island behind the menus. Sketch only, not game code.
// Every menu lives in a different corner of it, so going into a menu goes somewhere.
const T = THREE;
const INK = '#22262d', PAPER = '#f3f1ea', GOLD = '#f0b429', CORAL = '#e4513b';
const scene = new T.Scene();
const camera = new T.PerspectiveCamera(40, 16 / 9, 0.1, 400);
let renderer;

// ---------- small helpers ----------
const mat = (color, more = {}) => new T.MeshStandardMaterial({ color, roughness: 0.85, flatShading: true, ...more });
const glow = (color, power = 1) => new T.MeshStandardMaterial({ color, emissive: color, emissiveIntensity: power, roughness: 0.6 });
function put(geometry, material, x, y, z, parent = scene) {
  const m = new T.Mesh(geometry, typeof material === 'string' ? mat(material) : material);
  m.position.set(x, y, z);
  m.castShadow = m.receiveShadow = true;
  parent.add(m);
  return m;
}
const box = (w, h, d, c, x, y, z, p) => put(new T.BoxGeometry(w, h, d), c, x, y, z, p);
const cyl = (a, b, h, c, x, y, z, p, n = 12) => put(new T.CylinderGeometry(a, b, h, n), c, x, y, z, p);
const ball = (r, c, x, y, z, p, n = 20) => put(new T.SphereGeometry(r, n, n * 0.7 | 0), c, x, y, z, p);
const group = (x, y, z, turn = 0, p = scene) => {
  const g = new T.Group(); g.position.set(x, y, z); g.rotation.y = turn; p.add(g); return g;
};
const step = (a, b, v) => { const t = Math.min(1, Math.max(0, (v - a) / (b - a))); return t * t * (3 - 2 * t); };
const lerp = (a, b, t) => a + (b - a) * t;
let seed = 7;
const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
function picture(w, h, draw) {
  const c = document.createElement('canvas'); c.width = w; c.height = h;
  draw(c.getContext('2d'), w, h);
  const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; t.anisotropy = 8; return t;
}

// ---------- sky, light, sea ----------
const sky = new T.Mesh(new T.SphereGeometry(190, 32, 20), new T.ShaderMaterial({
  side: T.BackSide, depthWrite: false, fog: false,
  uniforms: { night: { value: 0 } },
  vertexShader: 'varying vec3 p; void main(){ p=normalize(position); gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }',
  fragmentShader: `varying vec3 p; uniform float night;
    float h(vec3 q){ return fract(sin(dot(q,vec3(12.9,78.2,37.7)))*43758.5); }
    void main(){
      float y=max(p.y,0.);
      vec3 day=mix(vec3(1.,.86,.66),vec3(.42,.78,.86),smoothstep(0.,.22,y));
      day=mix(day,vec3(.13,.47,.72),smoothstep(.15,.8,y));
      vec3 q=floor(p*110.); float s=step(.9965,h(q))*smoothstep(.75,.0,length(fract(p*110.)-.5));
      vec3 dark=mix(vec3(.20,.11,.33),vec3(.05,.06,.17),smoothstep(-.2,.6,p.y))+s*1.3;
      gl_FragColor=vec4(mix(day,dark,night),1.);
      #include <colorspace_fragment>
    }`,
}));
scene.add(sky);
scene.fog = new T.Fog('#bfe0dc', 70, 190);
const sun = new T.DirectionalLight('#ffe9c4', 3.1);
sun.position.set(34, 46, 38);
sun.castShadow = true;
sun.shadow.mapSize.set(2048, 2048);
Object.assign(sun.shadow.camera, { left: -48, right: 48, top: 48, bottom: -48, near: 10, far: 140 });
sun.shadow.bias = -0.0006; sun.shadow.normalBias = 0.05;
scene.add(sun, new T.HemisphereLight('#cdefff', '#7a6a55', 1.5));

const sea = new T.Mesh(new T.PlaneGeometry(380, 380, 90, 90).rotateX(-Math.PI / 2), mat('#1f93b4', { roughness: 0.35 }));
sea.receiveShadow = true; scene.add(sea);

// ---------- the island ----------
const VOLCANO = { x: -14, z: -15, r: 13, h: 18 };
function land(x, z) {
  const r = Math.hypot(x, z), a = Math.atan2(z, x);
  const edge = 32 + Math.sin(a * 3 + 1) * 1.4 + Math.sin(a * 7) * 0.7;
  let y = lerp(2, -2.4, step(edge - 6, edge, r));
  const d = Math.hypot(x - VOLCANO.x, z - VOLCANO.z);
  if (d < VOLCANO.r) y = Math.max(y, 2 + VOLCANO.h * Math.pow(1 - d / VOLCANO.r, 1.35) );
  if (d < 2.6) y = 2 + VOLCANO.h * Math.pow(1 - 2.6 / VOLCANO.r, 1.35) - (2.6 - d) * 0.5;
  return y;
}
{
  const g = new T.PlaneGeometry(76, 76, 120, 120).rotateX(-Math.PI / 2);
  const p = g.attributes.position, colors = [], c = new T.Color();
  for (let i = 0; i < p.count; i++) {
    const x = p.getX(i) + (rnd() - 0.5) * 0.25, z = p.getZ(i) + (rnd() - 0.5) * 0.25, y = land(x, z);
    p.setXYZ(i, x, y + (y > 3 ? (rnd() - 0.5) * 0.45 : 0), z);
    const d = Math.hypot(x - VOLCANO.x, z - VOLCANO.z);
    if (d < 2.7) c.set('#ff7a1c');
    else if (d < VOLCANO.r - 0.6) c.set(y > 13 ? '#4b2a58' : '#6b3f7e').offsetHSL(0, 0, (rnd() - 0.5) * 0.04);
    else if (y < 1.35) c.set('#f0d79a');
    else if (Math.hypot(x - 15, z + 13) < 10.5) c.set('#cf9d62');
    else if (Math.hypot(x - 1, z + 23) < 6.5) c.set('#3a3350');
    else c.set('#69b54f').offsetHSL(0, 0, (rnd() - 0.5) * 0.035);
    colors.push(c.r, c.g, c.b);
  }
  g.setAttribute('color', new T.Float32BufferAttribute(colors, 3));
  g.computeVertexNormals();
  put(g, mat('#ffffff', { vertexColors: true }), 0, 0, 0);
}
// Lava: the pool in the top, and streams down the front.
const lava = glow('#ff6a14', 0.9);
put(new T.CircleGeometry(2.5, 24).rotateX(-Math.PI / 2), lava, VOLCANO.x, land(VOLCANO.x + 2.3, VOLCANO.z) + 0.1, VOLCANO.z);
for (const [turn, far] of [[1.15, 10.5], [0.5, 7.5], [1.9, 8.5]]) {
  const pts = [];
  for (let d = 2.2; d < far; d += 0.5) {
    const a = turn + Math.sin(d * 0.8) * 0.13, x = VOLCANO.x + Math.cos(a) * d, z = VOLCANO.z + Math.sin(a) * d;
    pts.push(new T.Vector3(x, land(x, z) + 0.02, z));
  }
  put(new T.TubeGeometry(new T.CatmullRomCurve3(pts), 40, 0.5, 6), lava, 0, 0, 0);
}
const smoke = [0, 1, 2, 3, 4].map((i) => ball(1.5, mat('#8d7698', { transparent: true, opacity: 0.8 }), VOLCANO.x, 20 + i * 2, VOLCANO.z, scene, 8));

// Castle at the foot of the volcano.
{
  const g = group(-4.5, 2, -10, 0.2), stone = '#7e67a0', roof = '#4b3a86';
  box(5, 2.6, 3, stone, 0, 1.3, 0, g);
  for (const [x, z, h, r] of [[-2.6, 1.5, 4.6, 0.8], [2.6, 1.5, 4.6, 0.8], [-1.2, -1.4, 6.6, 0.95], [1.5, -1.2, 5.4, 0.8]]) {
    cyl(r, r * 1.08, h, stone, x, h / 2, z, g, 8);
    put(new T.ConeGeometry(r * 1.4, 1.9, 8), roof, x, h + 0.95, z, g);
    box(0.24, 0.5, 0.1, glow('#ffc246', 0.9), x, h - 1, z + r, g);
  }
  box(1.3, 1.7, 0.2, '#38264d', 0, 0.85, 1.55, g);
}

// Cardboard city and its crane.
const crane = group(15, 2, -8.5);
{
  const shades = ['#d9a764', '#c8934f', '#e2b776', '#b98345'];
  for (const [x, z, w, h] of [[10, -16, 3, 9], [13.6, -18.5, 3.2, 12.5], [17.6, -17.5, 3, 8], [20.8, -14, 3, 10.5], [22, -9.5, 2.6, 6.5], [9.4, -11.4, 2.4, 5]]) {
    const front = picture(128, 256, (c) => {
      c.fillStyle = shades[(x * 7 | 0) % 4]; c.fillRect(0, 0, 128, 256);
      c.fillStyle = 'rgba(80,45,15,.13)'; for (let i = 0; i < 128; i += 6) c.fillRect(i, 0, 2, 256);
      c.fillStyle = '#5b3d1f'; for (let r = 0; r < 7; r++) for (let k = 0; k < 4; k++) c.fillRect(13 + k * 28, 16 + r * 33, 15, 19);
    });
    const b = box(w, h, w, mat('#fff', { map: front }), x, 2 + h / 2, z); b.rotation.y = (rnd() - 0.5) * 0.3;
    box(w + 0.3, 0.25, w + 0.3, '#a8743a', x, 2 + h, z).rotation.y = b.rotation.y;
  }
  const yellow = '#f2b51f';
  box(0.9, 12, 0.9, yellow, 0, 6, 0, crane);
  const arm = group(0, 12.3, 0, 0, crane); crane.arm = arm;
  box(12, 0.6, 0.6, yellow, 3, 0, 0, arm);
  box(1.8, 1.3, 1.3, '#6d7278', -3, -0.4, 0, arm);
  put(new T.ConeGeometry(0.7, 1.8, 4), yellow, 0, 1, 0, arm);
  const hang = group(7.6, 0, 0, 0, arm); crane.hang = hang;
  cyl(0.05, 0.05, 4.6, INK, 0, -2.3, 0, hang, 5);
  box(1.4, 2.4, 1.4, '#2f7fd0', 0, -5.6, 0, hang);
  box(1.6, 0.25, 1.6, '#f3f1ea', 0, -4.35, 0, hang);
  box(0.95, 1.8, 0.1, '#e8eef2', 0, -5.7, 0.72, hang);
}

// Neon, sulking in broad daylight.
{
  const words = [['OPEN', '#ff3f9e'], ['LUCK', '#49e6ff'], ['NOPE', '#ffd23c']];
  [[-2.6, -22, 9], [1.4, -24, 13.5], [5, -22.5, 10]].forEach(([x, z, h], i) => {
    const front = picture(128, 256, (c) => {
      c.fillStyle = '#241c42'; c.fillRect(0, 0, 128, 256);
      const lit = ['#ff6bb5', '#6be9ff', '#ffe07a', '#38305c', '#38305c'];
      for (let r = 0; r < 14; r++) for (let k = 0; k < 8; k++) { c.fillStyle = lit[rnd() * 5 | 0]; c.fillRect(6 + k * 15, 8 + r * 18, 8, 9); }
    });
    box(3.2, h, 3.2, mat('#fff', { map: front, emissiveMap: front, emissive: '#ffffff', emissiveIntensity: 0.7 }), x, 2 + h / 2, z);
    const [word, color] = words[i];
    const sign = picture(256, 96, (c) => {
      c.fillStyle = '#171029'; c.fillRect(0, 0, 256, 96); c.strokeStyle = color; c.lineWidth = 7; c.strokeRect(8, 8, 240, 80);
      c.fillStyle = color; c.font = '56px "Bowlby One"'; c.textAlign = 'center'; c.fillText(word, 128, 69);
    });
    box(3.7, 1.4, 0.3, new T.MeshBasicMaterial({ map: sign }), x, 2 + h - 1.6, z + 1.8);
  });
}

// Giant office desk.
const desk = group(-24.5, 0, 5, 0.55);
{
  const top = 6.6;
  box(11, 0.5, 5.4, '#c99a62', 0, top, 0, desk);
  for (const x of [-4.9, 4.9]) for (const z of [-2.2, 2.2]) box(0.5, 7, 0.5, '#5b6672', x, top - 3.6, z, desk);
  box(4.2, 3.2, 2, '#e6dfcd', -1.6, top + 2.4, -1, desk);
  box(3.4, 2.4, 0.1, glow('#2d78c9', 0.35), -1.6, top + 2.5, 0.05, desk);
  box(1.6, 0.6, 1.4, '#d8d0bc', -1.6, top + 0.5, -1, desk);
  box(3.6, 0.25, 1.2, '#eee8d8', -1.6, top + 0.38, 1.4, desk);
  for (let r = 0; r < 3; r++) for (let k = 0; k < 9; k++) box(0.28, 0.12, 0.26, '#fffdf5', -3.1 + k * 0.37, top + 0.55, 1.05 + r * 0.34, desk);
  cyl(0.65, 0.6, 1.3, CORAL, 2, top + 0.9, 0.8, desk, 18);
  put(new T.TorusGeometry(0.38, 0.11, 8, 16), CORAL, 2.75, top + 0.9, 0.8, desk);
  cyl(0.56, 0.56, 0.05, '#4a2b1a', 2, top + 1.54, 0.8, desk, 18);
  for (let i = 0; i < 5; i++) box(1.7, 0.1, 2.2, ['#fff', '#f4f1e6'][i % 2], 4 + rnd() * 0.15, top + 0.3 + i * 0.1, 0.4, desk).rotation.y = rnd() * 0.3;
  for (const [i, c] of [[0, '#f0b429'], [1, '#62c274'], [2, '#ee6fa8']]) box(0.8, 0.02, 0.8, c, -4.4 + i * 0.35, top + 0.28 + i * 0.02, 1.6 - i * 0.6, desk).rotation.y = 0.2 * i;
}

// Seaside pier.
{
  const g = group(26, 0, 6, -0.12), wood = '#c99c67';
  for (let x = 0; x < 24; x += 0.8) box(0.7, 0.18, 3.6, x % 1.6 < 0.1 ? wood : '#bb8c57', x, 2.35, 0, g);
  for (let x = 1; x < 24; x += 4) for (const z of [-1.5, 1.5]) cyl(0.17, 0.17, 5, '#8a643c', x, 0.2, z, g, 7);
  for (const z of [-1.8, 1.8]) { box(24, 0.12, 0.12, '#fff', 11.6, 3.3, z, g); for (let x = 0; x < 24; x += 2) box(0.12, 1, 0.12, '#fff', x, 2.9, z, g); }
  box(6, 0.3, 7, wood, 23, 2.3, 0, g);
  for (let i = 0; i < 6; i++) cyl(1.25 - i * 0.1, 1.35 - i * 0.1, 1.5, i % 2 ? '#fbfaf5' : CORAL, 23.6, 3.2 + i * 1.5, -0.6, g, 18);
  cyl(0.6, 0.6, 1.1, glow('#ffe69a', 0.8), 23.6, 12, -0.6, g); put(new T.ConeGeometry(1, 1.1, 16), CORAL, 23.6, 13.1, -0.6, g);
  // Helter skelter.
  const h = group(8.4, 2.4, -4.6, 0, g);
  cyl(0, 0, 0.1, wood, 0, 0, 0, h); box(5, 0.3, 5, wood, 0, -0.05, 0, h);
  for (let i = 0; i < 7; i++) cyl(1.5 - i * 0.13, 1.63 - i * 0.13, 1.1, i % 2 ? '#fbfaf5' : '#f0b429', 0, 0.6 + i * 1.1, 0, h, 18);
  put(new T.ConeGeometry(1.3, 1.8, 18), CORAL, 0, 8.7, 0, h);
  const slide = []; for (let i = 0; i <= 60; i++) { const a = i / 60 * Math.PI * 5; slide.push(new T.Vector3(Math.cos(a) * (1.4 + i * 0.014), 7 - i * 0.112, Math.sin(a) * (1.4 + i * 0.014))); }
  put(new T.TubeGeometry(new T.CatmullRomCurve3(slide), 120, 0.3, 6), '#5aa2e8', 0, 0, 0, h);
  for (let i = 0; i < 4; i++) { // beach huts
    const x = 24.5 + i * 0.4, z = 12.5 + i * 2.7, c = ['#5aa2e8', '#ee6fa8', '#f0b429', '#4fd0c5'][i];
    const hut = group(x, land(x, z) - 0.1, z, -1.1);
    box(1.7, 2, 1.7, c, 0, 1, 0, hut); box(0.8, 1.4, 0.1, '#fff', 0, 0.75, 0.87, hut);
    const roof = put(new T.CylinderGeometry(1.35, 1.35, 1.9, 3), '#fbfaf5', 0, 2.3, 0, hut); roof.rotation.set(Math.PI / 2, 0, 0); roof.scale.z = 0.6; roof.rotation.y = Math.PI;
  }
}

// The whale from the trench, with the green on its back.
const whale = group(-25, 0.1, 30, 0.5);
{
  const blue = mat('#2c5f9e', { flatShading: false });
  const body = ball(3, blue, 0, 0, 0, whale, 28); body.scale.set(1.75, 0.72, 1);
  const tail = group(-5.4, 0.5, 0, 0, whale); whale.tail = tail;
  for (const s of [-1, 1]) { const f = ball(1.1, blue, -0.9, 0.6, s * 0.95, tail); f.scale.set(0.75, 0.2, 1.2); f.rotation.y = s * 0.5; }
  const neck = cyl(0.35, 1, 2.2, blue, 0, 0.2, 0, tail); neck.rotation.z = 1.2;
  cyl(1.5, 1.6, 0.3, '#69c35a', 0.2, 2.15, 0, whale, 24); cyl(0.05, 0.05, 2, '#fff', 0.6, 3.2, 0, whale, 6);
  const f = box(1, 0.6, 0.05, CORAL, 1.1, 3.9, 0, whale); f.castShadow = false;
  for (const s of [-1, 1]) ball(0.14, INK, 4, 0.75, s * 1.75, whale, 10);
}

// Planets, for Online.
const planets = group(9, 33, -26);
{
  ball(4, '#e9a06a', 0, 0, 0, planets, 26);
  for (const y of [-1.7, -0.2, 1.4]) { const r = Math.sqrt(16 - y * y) + 0.03; cyl(r, r, 0.6, '#fbe3c0', 0, y, 0, planets, 26); }
  const ring = put(new T.RingGeometry(5.3, 7.2, 60), new T.MeshBasicMaterial({ color: '#f6dfb4', side: T.DoubleSide }), 0, 0, 0, planets); ring.castShadow = false; ring.rotation.set(1.25, 0.3, 0);
  const small = group(-11, 3.5, 3, 0, planets); planets.small = small;
  ball(2, '#62c274', 0, 0, 0, small, 14); cyl(0.05, 0.05, 1.8, '#fff', 0, 2.7, 0, small, 6); box(0.95, 0.55, 0.05, CORAL, 0.5, 3.3, 0, small);
  for (let i = 0; i < 9; i++) { const v = new T.Vector3(rnd() - 0.5, rnd() - 0.5, rnd() - 0.5).setLength(1.95); put(new T.ConeGeometry(0.28, 0.8, 6), '#2f8a4f', v.x, v.y, v.z, small).quaternion.setFromUnitVectors(new T.Vector3(0, 1, 0), v.clone().normalize()); }
  ball(1.2, '#8c86c9', -5.5, -3.8, 6, planets, 12); ball(0.8, '#d5dbe4', 7.5, 5, 3, planets, 10);
}

// ---------- the road that joins everything up ----------
const road = (() => {
  const spots = [[3, 10.2], [9, 7], [16, 3], [19, -2], [13, -4.6], [6, -3.5], [0, -3.2], [-5, -2.6], [-10, -1]];
  const pts = spots.map(([x, z]) => new T.Vector3(x, 2.35, z));
  for (let i = 0; i <= 30; i++) {
    const t = i / 30, a = 1.75 + t * Math.PI * 2.6, r = lerp(11.6, 3.4, t), x = VOLCANO.x + Math.cos(a) * r, z = VOLCANO.z + Math.sin(a) * r;
    const out = land(VOLCANO.x + Math.cos(a) * (r - 0.8), VOLCANO.z + Math.sin(a) * (r - 0.8));
    pts.push(new T.Vector3(x, Math.max(2.35, out + 0.25), z));
  }
  return new T.CatmullRomCurve3(pts, false, 'centripetal');
})();
function ribbon(from, to, top, deep, color) {
  const n = 420, v = [], idx = [], p = new T.Vector3(), t = new T.Vector3();
  for (let i = 0; i <= n; i++) {
    road.getPointAt(i / n, p); road.getTangentAt(i / n, t);
    const l = Math.hypot(t.x, t.z) || 1, sx = -t.z / l, sz = t.x / l;
    for (const [s, y] of [[from, -deep], [from, top], [to, top], [to, -deep]]) v.push(p.x + sx * s, p.y + y, p.z + sz * s);
    if (i < n) for (let k = 0; k < 3; k++) { const a = i * 4 + k; idx.push(a, a + 1, a + 4, a + 1, a + 5, a + 4); }
  }
  const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(v, 3)); g.setIndex(idx); g.computeVertexNormals();
  put(g, mat(color, { side: T.DoubleSide }), 0, 0, 0);
}
ribbon(-0.75, 0.75, 0, 0.3, '#8bd86e'); ribbon(-1, -0.75, 0.2, 0.5, '#fbfaf5'); ribbon(0.75, 1, 0.2, 0.5, '#fbfaf5');

// ---------- trees, clouds ----------
for (let i = 0; i < 46; i++) {
  const a = rnd() * 6.283, r = 10 + rnd() * 17, x = Math.cos(a) * r, z = Math.sin(a) * r;
  const clear = Math.hypot(x - VOLCANO.x, z - VOLCANO.z) > 14 && Math.hypot(x - 15, z + 13) > 11.5 && Math.hypot(x - 1, z + 23) > 7.5
    && Math.hypot(x / 16, (z - 17) / 10) > 1 && Math.hypot(x + 24.5, z - 5) > 6.5 && Math.hypot(x + 9, z - 5) > 8.5 && Math.hypot(x - 21, z - 14) > 5
    && Math.hypot(x + 4.5, z + 10) > 5 && land(x, z) > 1.7 && road.getPoints(60).every((q) => Math.hypot(q.x - x, q.z - z) > 2);
  if (!clear) continue;
  const s = 0.8 + rnd() * 0.7;
  cyl(0.14 * s, 0.2 * s, 1 * s, '#80552f', x, 2 + 0.4 * s, z, scene, 6);
  put(new T.IcosahedronGeometry(1.05 * s, 0), ['#3f9a48', '#55ab4a', '#2f8650'][i % 3], x, 2 + 1.6 * s, z);
}
const clouds = [[-36, 25, -50, 1.6], [30, 33, -60, 2], [52, 22, -34, 1.4], [-58, 31, -30, 1.8], [2, 40, -80, 2.4]].map(([x, y, z, s]) => {
  const g = group(x, y, z); g.scale.setScalar(s);
  for (const [a, b, r] of [[0, 0, 2.6], [2.6, -0.4, 2], [-2.6, -0.5, 1.9], [4.4, -0.9, 1.2], [-4.4, -0.9, 1.2]]) ball(r, mat('#fffaf0', { emissive: '#fff4e0', emissiveIntensity: 0.25 }), a, b, 0, g, 9).castShadow = false;
  return g;
});

// ---------- the menu green ----------
const GREEN_Y = 2.5;
{
  const oval = (a, b) => { const s = new T.Shape(); s.absellipse(0, 0, a, b, 0, Math.PI * 2); return s; };
  const flat = (s, d, c, y) => put(new T.ExtrudeGeometry(s, { depth: d, bevelEnabled: false, curveSegments: 64 }).rotateX(Math.PI / 2), mat(c, { flatShading: false }), 0, y, 17);
  const mown = picture(512, 512, (c) => { for (let i = 0; i < 16; i++) { c.fillStyle = i % 2 ? '#7fd064' : '#8bda70'; c.fillRect(i * 32, 0, 32, 512); } });
  mown.wrapS = mown.wrapT = T.RepeatWrapping; mown.repeat.set(1 / 24, 1 / 24);
  const g = flat(oval(14, 7.5), 0.6, '#ffffff', GREEN_Y); g.material.map = mown;
  const kerb = oval(14.5, 8); kerb.holes.push(oval(14, 7.5)); flat(kerb, 0.9, '#fbfaf5', GREEN_Y + 0.28);
}
const FLAGS = ['Local', 'Online', 'Your ball', 'Results', 'Settings'].map((name, i) => {
  const x = [-12, -7.4, -2.6, 2.2, 6.9][i], z = [15.8, 13.5, 12.5, 12.7, 13.9][i];
  put(new T.CircleGeometry(0.62, 28).rotateX(-Math.PI / 2), new T.MeshBasicMaterial({ color: '#16241a' }), x, GREEN_Y + 0.02, z).castShadow = false;
  put(new T.RingGeometry(0.62, 0.74, 28).rotateX(-Math.PI / 2), '#ffffff', x, GREEN_Y + 0.025, z).castShadow = false;
  const g = group(x, GREEN_Y, z);
  cyl(0.055, 0.055, 4.4, '#fbfaf5', 0, 2.2, 0, g, 8); ball(0.13, GOLD, 0, 4.45, 0, g, 10);
  const face = (back, ink) => picture(768, 300, (c) => {
    c.fillStyle = back; c.fillRect(0, 0, 768, 300); c.fillStyle = ink; c.textAlign = 'center'; c.textBaseline = 'middle';
    c.font = '132px "Bowlby One"'; const w = c.measureText(name).width; if (w > 670) c.font = `${132 * 670 / w | 0}px "Bowlby One"`; c.fillText(name, 384, 162);
  });
  const looks = [face(CORAL, '#fff8ec'), face(GOLD, INK)];
  const cloth = put(new T.PlaneGeometry(3.7, 1.45, 20, 4).translate(1.85, 0, 0), new T.MeshStandardMaterial({ map: looks[0], side: T.DoubleSide, roughness: 0.9 }), 0.05, 3.6, 0, g);
  cloth.rest = cloth.geometry.attributes.position.array.slice();
  return { name, x, z, g, cloth, looks, lift: 0, centre: new T.Vector3(x + 1.9, GREEN_Y + 3.6, z) };
});
{ // Quit is a bunker.
  const x = 11.4, z = 17.2;
  const s = new T.Shape(); s.moveTo(-1.5, 0); s.bezierCurveTo(-1.6, 1.4, 0.2, 0.9, 0.9, 1.2); s.bezierCurveTo(2, 1.5, 1.9, -0.6, 1, -0.9); s.bezierCurveTo(0, -1.5, -1.4, -1.2, -1.5, 0);
  put(new T.ShapeGeometry(s, 20).rotateX(-Math.PI / 2), mat('#f0d79a', { flatShading: false }), x, GREEN_Y + 0.03, z).castShadow = false;
  const g = group(x, GREEN_Y, z - 0.7);
  box(0.16, 1.8, 0.12, '#8a643c', 0, 0.9, 0, g);
  const face = (back, ink) => picture(384, 200, (c) => { c.fillStyle = back; c.fillRect(0, 0, 384, 200); c.fillStyle = ink; c.textAlign = 'center'; c.font = '108px "Bowlby One"'; c.fillText('Quit', 192, 138); });
  const looks = [face('#a97842', '#fff8ec'), face(GOLD, INK)];
  const cloth = box(1.9, 0.98, 0.14, mat('#fff', { map: looks[0] }), 0, 1.75, 0.08, g);
  FLAGS.push({ name: 'Quit', x, z: z + 0.1, g, cloth, looks, lift: 0, sign: true, centre: new T.Vector3(x, GREEN_Y + 1.75, z) });
}
const TEE = new T.Vector3(0, GREEN_Y, 21.3);
// The aim line follows Henry's rules: plain white, no arrowhead, a bit narrower than the ball, fades out.
const aim = new T.Mesh(new T.PlaneGeometry(0.62, 1).rotateX(-Math.PI / 2).translate(0, 0, -0.5), new T.ShaderMaterial({
  transparent: true, depthWrite: false,
  vertexShader: 'varying vec2 u; void main(){ u=uv; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }',
  fragmentShader: 'varying vec2 u; void main(){ gl_FragColor=vec4(1.,1.,1.,.92*(1.-smoothstep(.35,1.,u.y))); }',
}));
aim.position.set(TEE.x, GREEN_Y + 0.04, TEE.z); scene.add(aim);

// ---------- balls ----------
const dimples = picture(2048, 1024, (c, w, h) => {
  c.fillStyle = '#fff'; c.fillRect(0, 0, w, h);
  for (let i = 0; i < 340; i++) {
    const y = 1 - (i + 0.5) / 170, a = (i * 2.399963) % 6.2832, th = Math.acos(y), s = Math.max(0.08, Math.sin(th));
    for (const wrap of [-1, 0, 1]) {
      c.save(); c.translate((a / 6.2832 + wrap) * w, th / Math.PI * h); c.scale(1 / s, 1);
      const g = c.createRadialGradient(0, 0, 4, 0, 0, 24); g.addColorStop(0, '#666'); g.addColorStop(0.75, '#999'); g.addColorStop(1, '#fff');
      c.fillStyle = g; c.beginPath(); c.arc(0, 0, 24, 0, 7); c.fill(); c.restore();
    }
  }
});
dimples.colorSpace = T.NoColorSpace;
const around = (n) => Array.from({ length: n }, (_, i) => { const y = 1 - (i + 0.5) * 2 / n, r = Math.sqrt(1 - y * y), a = i * 2.399963; return [Math.cos(a) * r, y, Math.sin(a) * r]; });
const SPOTS = around(22), PHI = 1.618, FOOT = [[0, 1, PHI], [0, -1, PHI], [0, 1, -PHI], [0, -1, -PHI], [1, PHI, 0], [-1, PHI, 0], [1, -PHI, 0], [-1, -PHI, 0], [PHI, 0, 1], [-PHI, 0, 1], [PHI, 0, -1], [-PHI, 0, -1]].map((v) => v.map((n) => n / Math.hypot(1, PHI)));
const nearest = (list, x, y, z) => { let m = -1; for (const p of list) { const d = p[0] * x + p[1] * y + p[2] * z; if (d > m) m = d; } return m; };
const soft = (e, v) => Math.min(1, Math.max(0, (v - e) / 0.012 + 0.5));
// Each pattern says how much of the second colour shows at a point on the ball. +z is the front.
const PATTERNS = {
  Plain: () => 0,
  Band: (x, y) => 1 - soft(0.3, Math.abs(y)),
  Spots: (x, y, z) => soft(0.945, nearest(SPOTS, x, y, z)),
  'Beach ball': (x, y, z) => (Math.floor((Math.atan2(z, x) / Math.PI + 1) * 3 + 0.5) % 2 ? 1 : 0),
  Football: (x, y, z) => soft(0.935, nearest(FOOT, x, y, z)),
  'Lucky eight': (x, y, z) => soft(0.86, z),
  Eyeball: (x, y, z) => soft(0.8, z),
  'Not amused': () => 0,
};
const skins = new Map();
function skin(look) {
  const key = [look.colour, look.second, look.pattern].join();
  if (skins.has(key)) return skins.get(key);
  const t = picture(1024, 512, (c, w, h) => {
    const a = new T.Color(look.colour).convertLinearToSRGB(), b = new T.Color(look.second).convertLinearToSRGB(), f = PATTERNS[look.pattern];
    const img = c.createImageData(w, h), d = img.data;
    for (let j = 0, i = 0; j < h; j++) {
      const th = (j + 0.5) / h * Math.PI, y = Math.cos(th), s = Math.sin(th);
      for (let k = 0; k < w; k++, i += 4) {
        const p = (k + 0.5) / w * 6.28318, m = f(-Math.cos(p) * s, y, Math.sin(p) * s);
        d[i] = lerp(a.r, b.r, m) * 255; d[i + 1] = lerp(a.g, b.g, m) * 255; d[i + 2] = lerp(a.b, b.b, m) * 255; d[i + 3] = 255;
      }
    }
    c.putImageData(img, 0, 0);
    const X = w / 4, Y = h / 2, dark = look.pattern === 'Not amused' ? look.second : INK; c.fillStyle = dark; c.strokeStyle = dark; c.lineCap = 'round';
    if (look.pattern === 'Lucky eight') { c.font = '96px "Bowlby One"'; c.textAlign = 'center'; c.fillText('8', X, Y + 36); }
    if (look.pattern === 'Eyeball') { c.beginPath(); c.arc(X, Y, 46, 0, 7); c.fill(); c.fillStyle = '#fff'; c.beginPath(); c.arc(X + 18, Y - 18, 13, 0, 7); c.fill(); }
    if (look.pattern === 'Not amused') {
      c.lineWidth = 11; for (const s of [-1, 1]) { c.beginPath(); c.arc(X + s * 40, Y - 14, 13, 0, 7); c.fill(); c.beginPath(); c.moveTo(X + s * 60, Y - 40); c.lineTo(X + s * 20, Y - 40); c.stroke(); }
      c.beginPath(); c.moveTo(X - 32, Y + 44); c.lineTo(X + 32, Y + 44); c.stroke();
    }
  });
  skins.set(key, t); return t;
}
// Hats sit upright on a ball of radius 1, whatever the ball is doing underneath.
const HATS = {
  None() {},
  'Flat cap'(g) { const c = '#7b6a55'; const top = ball(0.72, c, 0, 0.92, -0.05, g); top.scale.set(1, 0.36, 1.05); const peak = ball(0.5, '#655643', 0, 0.86, 0.6, g); peak.scale.set(1, 0.14, 0.8); peak.rotation.x = 0.25; },
  'Traffic cone'(g) { box(1.15, 0.1, 1.15, '#e8602c', 0, 0.93, 0, g); cyl(0.12, 0.44, 1.35, '#f06a2c', 0, 1.62, 0, g, 20); cyl(0.26, 0.335, 0.3, '#fff', 0, 1.62, 0, g, 20); },
  Viking(g) { const s = put(new T.SphereGeometry(0.86, 24, 10, 0, 6.3, 0, 1.45), mat('#9aa3ad', { metalness: 0.5, roughness: 0.4, flatShading: false }), 0, 0.42, 0, g); s.scale.y = 1.05; cyl(0.88, 0.9, 0.17, '#b98a3d', 0, 0.55, 0, g, 24); for (const k of [-1, 1]) { const horn = new T.QuadraticBezierCurve3(new T.Vector3(k * 0.75, 0.85, 0), new T.Vector3(k * 1.4, 0.9, 0), new T.Vector3(k * 1.35, 1.6, 0)); for (let i = 0; i < 18; i++) { const p = horn.getPoint(i / 17); ball(0.21 * (1 - i / 21), '#f4ead2', p.x, p.y, p.z, g, 10); } } },
  Propeller(g) { for (let i = 0; i < 6; i++) put(new T.SphereGeometry(0.8, 6, 10, i * Math.PI / 3, Math.PI / 3, 0, 1.4), mat([CORAL, GOLD, '#5aa2e8'][i % 3], { flatShading: false }), 0, 0.42, 0, g); cyl(0.05, 0.05, 0.3, INK, 0, 1.35, 0, g); g.whirl = box(1.5, 0.05, 0.2, '#fff', 0, 1.5, 0, g); },
  Crown(g) { const gold = mat('#f3bd2f', { metalness: 0.55, roughness: 0.35 }); cyl(0.68, 0.62, 0.36, gold, 0, 0.95, 0, g, 20); for (let i = 0; i < 7; i++) { const a = i / 7 * 6.283, x = Math.cos(a) * 0.6, z = Math.sin(a) * 0.6; put(new T.ConeGeometry(0.2, 0.5, 4), gold, x, 1.32, z, g); ball(0.09, CORAL, x, 1.6, z, g, 8); } },
  'Rubber duck'(g) { const y = mat('#ffd12e', { flatShading: false, roughness: 0.4 }); const b = ball(0.5, y, 0, 1.25, -0.08, g); b.scale.set(1, 0.78, 1.25); ball(0.33, y, 0, 1.8, 0.24, g); const k = ball(0.17, '#f0762a', 0, 1.75, 0.58, g, 10); k.scale.set(1.2, 0.4, 1); for (const s of [-1, 1]) ball(0.05, INK, s * 0.15, 1.88, 0.52, g, 8); const t = put(new T.ConeGeometry(0.2, 0.42, 8), y, 0, 1.45, -0.72, g); t.rotation.x = -0.9; },
  'Smaller ball'(g) { ball(0.42, mat('#fbfaf5', { flatShading: false, roughness: 0.4 }), 0, 1.38, 0, g); ball(0.17, mat('#fbfaf5', { flatShading: false, roughness: 0.4 }), 0, 1.95, 0, g); },
};
function makeBall(radius, parent = scene) {
  const g = group(0, 0, 0, 0, parent);
  const body = put(new T.SphereGeometry(1, 48, 32), new T.MeshStandardMaterial({ roughness: 0.38, bumpMap: dimples, bumpScale: 1.8 }), 0, 0, 0, g);
  const hat = group(0, 0, 0, 0, g);
  g.scale.setScalar(radius); g.radius = radius; g.body = body; g.hat = hat;
  g.wear = (look) => {
    const s = skin(look); if (body.material.map !== s) { body.material.map = s; body.material.needsUpdate = true; }
    if (g.hatName !== look.hat) { hat.clear(); hat.whirl = null; HATS[look.hat](hat); g.hatName = look.hat; }
  };
  g.roll = (dx, dz) => { const l = Math.hypot(dx, dz); if (l > 1e-5) body.quaternion.premultiply(new T.Quaternion().setFromAxisAngle(new T.Vector3(dz / l, 0, -dx / l), l / radius)); };
  return g;
}
const hero = makeBall(0.42);            // on the menu green
const shown = makeBall(1.1);            // in "Your ball"
const line = Array.from({ length: 8 }, () => makeBall(0.62)); // everyone, in Local

// "Your ball" stand, by the sea.
const STAND = new T.Vector3(21, 2.5, 13.5);
{ cyl(3.6, 3.75, 0.5, '#fbfaf5', STAND.x, 2.15, STAND.z, scene, 48); cyl(3.3, 3.3, 0.5, '#86d66b', STAND.x, 2.25, STAND.z, scene, 48); }
const standHole = put(new T.CircleGeometry(1.35, 32).rotateX(-Math.PI / 2), new T.MeshBasicMaterial({ color: '#16241a' }), STAND.x, STAND.y + 0.02, STAND.z); standHole.castShadow = false; standHole.visible = false;
// Local: the first tee, under the volcano.
const FIRST = new T.Vector3(-8.5, 2.45, 4.2);
{ box(15.5, 0.5, 2.6, '#a97842', FIRST.x, 2.1, FIRST.z); box(15, 0.5, 2.1, '#86d66b', FIRST.x, 2.2, FIRST.z); }

// The end of a course: everyone on a column, the better the taller.
const columns = line.map((_, i) => { const m = cyl(0.8, 0.95, 1, '#6b4a7c', FIRST.x, 0, FIRST.z, scene, 9); m.visible = false; const top = cyl(0.82, 0.82, 0.16, glow('#ff7a1c', 0.8), 0, 0.5, 0, m, 9); m.top = top; return m; });

// Balls that never stop playing, up the road and out of the volcano.
const strollers = ['#f0b429', '#5aa2e8', '#ee6fa8', '#fbfaf5', '#ef7d3c'].map((c, i) => ({ m: ball(0.36, mat(c, { flatShading: false, roughness: 0.4 }), 0, 0, 0, scene, 14), t: i / 5, fly: -1 }));

// ---------- bits: trails and celebrations ----------
const BITS = 700, bits = [];
const bitMesh = { box: new T.InstancedMesh(new T.BoxGeometry(1, 1, 1), new T.MeshStandardMaterial({ roughness: 0.7, emissive: '#fff', emissiveIntensity: 0 }), BITS), ball: new T.InstancedMesh(new T.SphereGeometry(0.5, 10, 8), new T.MeshBasicMaterial(), BITS) };
for (const m of Object.values(bitMesh)) { m.frustumCulled = false; m.setColorAt(0, new T.Color('#fff')); scene.add(m); }
function bit(o) { if (bits.length >= BITS) bits.shift(); bits.push({ kind: 'ball', p: new T.Vector3(), v: new T.Vector3(), g: 0, drag: 0, size: 0.2, grow: 0, life: 1, age: 0, color: new T.Color('#fff'), spin: 0, r: new T.Euler(Math.random() * 6, Math.random() * 6, 0), floor: -99, ...o }); }
const M = new T.Matrix4(), Q = new T.Quaternion(), S = new T.Vector3();
function moveBits(dt) {
  const n = { box: 0, ball: 0 };
  for (let i = bits.length - 1; i >= 0; i--) {
    const b = bits[i]; b.age += dt; if (b.age > b.life) { bits.splice(i, 1); continue; }
    b.v.y -= b.g * dt; b.v.multiplyScalar(Math.exp(-b.drag * dt)); b.p.addScaledVector(b.v, dt);
    if (b.p.y < b.floor) { b.p.y = b.floor; b.v.set(0, 0, 0); b.spin = 0; }
    b.r.x += b.spin * dt; b.r.z += b.spin * 0.7 * dt;
    const s = b.size * (1 + b.grow * b.age) * (b.flat ? 1 : Math.min(1, (b.life - b.age) / (b.life * 0.4)));
    S.set(s, s, s); if (b.shape) S.set(b.shape[0], b.shape[1], b.shape[2]).multiplyScalar(s);
    const m = bitMesh[b.kind]; m.setMatrixAt(n[b.kind], M.compose(b.p, Q.setFromEuler(b.r), S)); m.setColorAt(n[b.kind]++, b.color);
  }
  for (const k in n) { bitMesh[k].count = n[k]; bitMesh[k].instanceMatrix.needsUpdate = true; bitMesh[k].instanceColor.needsUpdate = true; }
}
const col = (...c) => new T.Color(c[Math.random() * c.length | 0]);
const any = (n) => (Math.random() - 0.5) * 2 * n;
// `turn` is which way the ball is rolling.
const TRAILS = {
  None() {},
  Smoke(p, look) { bit({ p: p.clone(), v: new T.Vector3(any(0.3), 0.7, any(0.3)), size: 0.45, grow: 1.4, life: 1.1, color: col('#d9d6d0', '#bdb9b3', '#f3f1ea') }); },
  Fire(p) { bit({ p: p.clone().add(new T.Vector3(any(0.3), any(0.3), any(0.3))), v: new T.Vector3(any(0.4), 1.8, any(0.4)), size: 0.6, life: 0.65, color: col('#ff5a1f', '#ff9a24', '#ffd23c') }); },
  Bubbles(p) { if (Math.random() < 0.45) bit({ p: p.clone(), v: new T.Vector3(any(0.5), 0.9 + Math.random(), any(0.5)), size: 0.15 + Math.random() * 0.3, life: 1.6, color: col('#bff1fb', '#e9fcff', '#8fdcf0') }); },
  Paint(p, look, turn) { bit({ kind: 'box', flat: true, p: p.clone().setY(p.y - 1.07), r: new T.Euler(0, turn, 0), shape: [1.1, 0.02, 0.5], size: 1, life: 1.9, color: new T.Color(look.colour) }); },
  'Loo roll'(p, look, turn) { bit({ kind: 'box', flat: true, p: p.clone().setY(p.y - 1.06), r: new T.Euler(0, turn, 0), shape: [0.85, 0.02, 0.36], size: 1, life: 2.1, color: col('#ffffff') }); },
  Sparks(p) { for (let i = 0; i < 2; i++) bit({ p: p.clone().setY(p.y - 0.9), v: new T.Vector3(any(2.4), 2 + Math.random() * 2.5, any(2.4)), g: 11, size: 0.12, life: 0.7, color: col('#fff6c9', '#ffc93c', '#ff9a24') }); },
};
const PARTY = ['#e4513b', '#f0b429', '#5aa2e8', '#62c274', '#ee6fa8', '#fbfaf5'];
const paper = (p, v, more = {}) => bit({ kind: 'box', p, v, g: 7, drag: 1.4, shape: [1, 0.08, 0.6], size: 0.26, life: 2.6, spin: 5 + Math.random() * 6, color: col(...PARTY), floor: STAND.y + 0.05, ...more });
const later = [];
const PARTIES = {
  'A quiet nod'() {},
  Confetti(p) { for (let i = 0; i < 190; i++) paper(p.clone(), new T.Vector3(any(4.4), 7 + Math.random() * 7, any(4.4))); },
  'One sad popper'(p) { for (let i = 0; i < 4; i++) paper(p.clone(), new T.Vector3(any(0.9), 4.2 + Math.random() * 1.2, any(0.6)), { size: 0.34 }); },
  Fireworks(p) {
    [0, 0.45, 0.9].forEach((wait, k) => later.push({ wait, run() {
      const c = PARTY[(k * 2) % 5], at = p.clone().add(new T.Vector3([-2.4, 1.6, 0][k], [4.2, 5, 3.4][k], -2));
      for (let i = 0; i < 90; i++) { const v = new T.Vector3(any(1), any(1), any(1)).setLength(5.4 + any(0.8)); bit({ p: at.clone(), v, g: 2.5, drag: 1.7, size: 0.2, life: 1.3, color: col(c, '#fff3d0') }); }
    } }));
  },
  'Small volcano'(p) { for (let k = 0; k < 26; k++) later.push({ wait: k * 0.045, run() { for (let i = 0; i < 6; i++) bit({ p: p.clone().add(new T.Vector3(any(0.4), 0, any(0.4))), v: new T.Vector3(any(1.8), 8 + any(2), any(1.8)), g: 13, size: 0.42, life: 1.4, floor: STAND.y + 0.05, color: col('#ff4d14', '#ff8a1c', '#ffd23c', '#5a2d3f') }); } }); },
  'Lost balloon'(p, look) { bit({ p: p.clone(), v: new T.Vector3(0.35, 2, 0), shape: [1, 1.2, 1], r: new T.Euler(0, 0, 0), size: 1.5, life: 4.2, flat: true, color: new T.Color(look.colour) }); bit({ kind: 'box', p: p.clone().add(new T.Vector3(0, -1.55, 0)), v: new T.Vector3(0.35, 2, 0), r: new T.Euler(0, 0, 0), shape: [0.03, 1.4, 0.03], size: 1, life: 4.2, flat: true, color: col('#fff') }); },
};

// ---------- where the camera stands ----------
// `side` slides the picture sideways, leaving room for a panel.
const VIEWS = {
  splash: { at: [0, 20, 66], look: [-9, 11.5, -6], fov: 38 },
  menu: { at: [0.4, 8.6, 39], look: [0.4, 5.6, 13], fov: 40 },
  who: { at: [-8.5, 6.6, 20], look: [-9, 5.6, 0], fov: 44 },
  where: { at: [-8.5, 7.4, 20], look: [-10, 8.6, 0], fov: 44 },
  score: { at: [-8.5, 7.4, 20], look: [-10, 8.6, 0], fov: 44 },
  finish: { at: [-5, 6.4, 19.5], look: [-8.5, 7.4, 2], fov: 44, side: 0.17 },
  results: { at: [34, 9, 27], look: [44, 7.5, 2], fov: 42 },
  online: { at: [4, 26, 6], look: [4, 34.5, -26], fov: 42, night: 1 },
  ball: { at: [17.6, 5.4, 22.4], look: [21, 3.7, 13.5], fov: 40, side: 0.21 },
  options: { at: [-19.4, 10.8, 18.6], look: [-24.2, 8.3, 5], fov: 42, side: 0.21 },
};
