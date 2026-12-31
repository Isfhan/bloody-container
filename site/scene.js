// The 3D part of the page. It draws only when something moved, and only while it is on screen.
import * as T from './vendor/three-0.188.0.min.js'

const L = 4, D = 2.3, H = 2.7, FLOOR = .16, R = .62
const INK = '#16222b', RED = '#d3142f'
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x))
const ease = x => { x = clamp(x); return x * x * (3 - 2 * x) }
const span = (t, a, b) => ease((t - a) / (b - a))
const mix = (a, b, k) => a + (b - a) * k

// Fine streaks and wear, so that the steel does not look like plastic.
function wear() {
    const n = 128, d = new Uint8Array(n * n * 4); let seed = 7
    const rnd = () => (seed = seed * 16807 % 2147483647) / 2147483647
    const col = Array.from({ length: n }, () => rnd())
    for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
        const v = 255 * clamp(.62 + .3 * (col[x] - .5) + .22 * (rnd() - .5) + .16 * Math.sin(y / n * 6.283 + col[x] * 3)), i = (y * n + x) * 4
        d[i] = d[i + 1] = d[i + 2] = v; d[i + 3] = 255
    }
    const m = new T.DataTexture(d, n, n); m.wrapS = m.wrapT = T.RepeatWrapping; m.magFilter = T.LinearFilter; m.minFilter = T.LinearMipmapLinearFilter; m.generateMipmaps = true; m.anisotropy = 4; m.needsUpdate = true
    return m
}
const WEAR = wear()
const metal = (color, o = {}) => new T.MeshStandardMaterial({ color, roughness: .5, metalness: .35, roughnessMap: WEAR, ...o })
const M = {
    light: metal('#dfe6ea', { side: T.DoubleSide }), dark: metal('#5b6d79', { side: T.DoubleSide, metalness: .5 }),
    roof: metal('#f1f5f7', { side: T.DoubleSide }), frame: metal('#c9d3d9'), darkFrame: metal('#40525e', { metalness: .5 }),
    rod: metal('#c3ced5', { roughness: .32, metalness: .95 }), slot: metal('#1c2a33', { roughness: .7, metalness: .2 }),
    fill: metal('#f3f6f8', { roughness: .4, metalness: 0 }), cable: metal('#18242c', { roughness: .5, metalness: 0 }),
    red: new T.MeshPhysicalMaterial({ color: RED, roughness: .3, clearcoat: 1, clearcoatRoughness: .1 }),
    plates: ['#4f6674', '#7d929e', '#b3c1c9'].map(c => metal(c, { roughness: .36, metalness: .6 })),
    own: new T.MeshPhysicalMaterial({ color: '#ffffff', roughness: .12, transparent: true, opacity: .8, clearcoat: 1 }),
    drop: new T.MeshPhysicalMaterial({ color: '#c20d26', roughness: .13, clearcoat: 1, clearcoatRoughness: .02, envMapIntensity: 1.5 }),
}
// The drop is liquid: waves run down it, light comes out on the far side, and at night it is a lamp.
const U = { time: { value: 0 }, wob: { value: 0 }, glow: { value: 0 } }
M.drop.onBeforeCompile = s => {
    Object.assign(s.uniforms, { uTime: U.time, uWob: U.wob, uGlow: U.glow })
    s.vertexShader = 'uniform float uTime, uWob;\n' + s.vertexShader.replace('#include <beginnormal_vertex>', `#include <beginnormal_vertex>
        float body = 1. - smoothstep(.7, 1.85, position.y), run = position.y * 4.2 - uTime * 9. + modelMatrix[3][0];
        objectNormal = normalize(objectNormal + vec3(0., -cos(run) * uWob * 3.4 * body, 0.));`)
        .replace('#include <begin_vertex>', '#include <begin_vertex>\n transformed += normal * (sin(run) + .5 * sin(atan(position.z, position.x) * 2. + uTime * 6.)) * uWob * body;')
    s.fragmentShader = 'uniform float uGlow;\n' + s.fragmentShader.replace('#include <emissivemap_fragment>', `#include <emissivemap_fragment>
        float nv = clamp(dot(normal, normalize(vViewPosition)), 0., 1.);
        float far = smoothstep(-.1, 1., dot(normal, normalize(vec3(.45, -.72, .5))));
        totalEmissiveRadiance += vec3(.62, .008, .03) * far * far * (1. - .5 * uGlow) + mix(vec3(.75, .004, .02), vec3(1.05, .16, .09), nv * nv * nv) * uGlow * (.25 + .8 * nv * nv);
        diffuseColor.rgb *= mix(.55, 1., nv);`)
}

function mesh(geometry, material, x = 0, y = 0, z = 0) {
    const m = new T.Mesh(geometry, material)
    m.position.set(x, y, z); m.castShadow = m.receiveShadow = true
    return m
}
const block = (w, h, d, material, x, y, z) => mesh(new T.BoxGeometry(w, h, d), material, x, y, z)

// A sheet of corrugated steel in the x-y plane, its foot at y = 0, ribs standing out towards +z.
function sheet(w, h, ribs, deep) {
    const step = w / ribs, line = []
    for (let i = 0; i < ribs; i++) for (const [a, z] of [[0, 0], [.3, 0], [.42, deep], [.88, deep]]) line.push([-w / 2 + (i + a) * step, z])
    line.push([w / 2, 0])
    const p = []
    for (let i = 1; i < line.length; i++) {
        const [a, az] = line[i - 1], [b, bz] = line[i]
        p.push(a, 0, az, b, 0, bz, b, h, bz, a, 0, az, b, h, bz, a, h, az)
    }
    const g = new T.BufferGeometry()
    const uv = []; for (let i = 0; i < p.length; i += 3) uv.push(p[i] * .9, p[i + 1] * .22)
    g.setAttribute('position', new T.BufferAttribute(new Float32Array(p), 3)); g.setAttribute('uv', new T.BufferAttribute(new Float32Array(uv), 2)); g.computeVertexNormals()
    return g
}

// The logo's own outline, turned round its axis.
function dropShape() {
    const b = (t, a, c, d, e) => (1 - t) ** 3 * a + 3 * (1 - t) ** 2 * t * c + 3 * (1 - t) * t * t * d + t ** 3 * e
    const pts = []
    for (let i = 0; i <= 40; i++) { const t = i / 40; pts.push(new T.Vector2(b(t, 0, 7, 42, 42) / 42, (79 - b(t, 6, 24, 52, 79)) / 42)) }
    for (let i = 1; i <= 24; i++) { const a = i / 24 * Math.PI / 2; pts.push(new T.Vector2(Math.max(0, Math.cos(a)), -Math.sin(a))) }
    return new T.LatheGeometry(pts.reverse(), 80)
}
const DROP = dropShape()

function container() {
    const g = new T.Group(), roof = new T.Group(), wall = new T.Group(), px = L / 2 - .07, pz = D / 2 - .07
    g.add(block(L, FLOOR, D, M.frame, 0, FLOOR / 2, 0))
    const back = mesh(sheet(L - .2, H - .3, 9, .09), M.light, 0, FLOOR, -D / 2 + .04); g.add(back)
    for (const s of [-1, 1]) {
        const end = mesh(sheet(D - .2, H - .3, 5, .09), s < 0 ? M.dark : M.light, s * (L / 2 - .1), FLOOR, 0)
        end.rotation.y = s * Math.PI / 2; g.add(end)
        const f = s < 0 ? M.darkFrame : M.frame
        for (const z of [-pz, pz]) g.add(block(.14, H, .14, f, s * px, H / 2, z), block(.24, .2, .24, f, s * (L / 2 - .08), .1, z * 1.02), block(.24, .2, .24, f, s * (L / 2 - .08), H - .1, z * 1.02))
        g.add(block(.14, .16, D, f, s * px, H - .08, 0))
    }
    g.add(block(L, .16, .14, M.frame, 0, H - .08, -pz))
    // The doors' locking rods, on the dark end.
    for (const z of [-.72, -.24, .24, .72]) {
        g.add(mesh(new T.CylinderGeometry(.028, .028, H - .34, 10), M.rod, -L / 2 - .06, H / 2, z))
        for (const y of [.42, H - .42]) g.add(block(.08, .07, .14, M.darkFrame, -L / 2 - .05, y, z))
        g.add(block(.03, .05, .3, M.rod, -L / 2 - .1, .98, z + (z < 0 ? .13 : -.13)))
    }
    const top = mesh(sheet(L - .16, D - .16, 12, .05), M.roof, 0, .02, (D - .16) / 2); top.rotation.x = -Math.PI / 2
    roof.add(top, block(L, .08, .1, M.roof, 0, 0, pz + .02), block(L, .08, .1, M.roof, 0, 0, -pz - .02), block(.1, .08, D, M.roof, px + .02, 0, 0), block(.1, .08, D, M.roof, -px - .02, 0, 0))
    wall.position.set(0, FLOOR, D / 2 - .06)
    wall.add(mesh(sheet(L - .28, H - .34, 9, .09), M.light), block(L - .28, .12, .1, M.frame, 0, H - .28, .03))
    g.add(roof, wall)
    g.userData = { roof, wall }
    return g
}

function gauge(x) {
    const g = new T.Group(), h = 1.35
    g.add(block(.26, h, .06, M.slot, 0, h / 2, 0))
    const fill = block(.16, 1, .07, M.fill, 0, 0, .03), stop = block(.4, .07, .14, M.red, 0, 0, .04)
    g.add(fill, stop); g.position.set(x, .98, -D / 2 + .2)
    g.userData = { set(level, limit) { const l = Math.max(.02, level) * h; fill.scale.y = l; fill.position.y = l / 2; stop.position.y = limit * h } }
    return g
}

function cable(points) {
    const line = new T.CatmullRomCurve3(points.map(p => new T.Vector3(...p)), false, 'centripetal'), g = new T.TubeGeometry(line, 64, .055, 10)
    const m = mesh(g, M.cable), all = g.index.count
    m.userData.line = line
    m.userData.grow = k => { m.visible = k > .01; g.setDrawRange(0, Math.floor(all * clamp(k) / 60) * 60) }
    return m
}

const quad = 'varying vec2 vP; varying vec3 vW; void main() { vP = uv * 2. - 1.; vec4 w = modelMatrix * vec4(position, 1.); vW = w.xyz; gl_Position = projectionMatrix * viewMatrix * w; }'
const light = (uniforms, fragmentShader) => new T.ShaderMaterial({ uniforms, vertexShader: quad, fragmentShader: fragmentShader + '\n#include <tonemapping_fragment>\n#include <colorspace_fragment>\n}', transparent: true, depthWrite: false, premultipliedAlpha: true, blending: T.CustomBlending, blendSrc: T.OneFactor, blendDst: T.OneMinusSrcAlphaFactor })
// A polished floor: what stands on it shows in it, darkens it where they touch, and lights it at night.
const FLOOR_SHADER = `varying vec3 vW; uniform sampler2D uMirror; uniform vec2 uRes; uniform float uPolish, uShade; uniform vec3 uBoxes[3]; uniform vec4 uPools[3];
void main() {
    vec2 at = gl_FragCoord.xy / uRes; at.y = 1. - at.y;
    float away = length(vW.xz) * .1, wide = .004 + .01 * uPolish; vec4 seen = vec4(0.);
    for (int i = 0; i < 9; i++) { float a = float(i) * 2.4, r = sqrt(float(i) / 9.); seen += textureLod(uMirror, at + vec2(cos(a), sin(a) * 1.8) * r * wide, 1.6); }
    vec3 v = normalize(cameraPosition - vW); seen *= uPolish * mix(1., .35, v.y) * exp(-away * away * .5) / 9.;
    float dark = 0.; vec3 lit = vec3(0.);
    for (int i = 0; i < 3; i++) {
        vec2 q = abs(vW.xz - vec2(uBoxes[i].x, 0.)) - vec2(1.98, 1.13); float d = length(max(q, 0.)) + min(max(q.x, q.y), 0.);
        dark = max(dark, uBoxes[i].z * (.62 * exp(-max(d, 0.) * 5.) + .22 * exp(-max(d, 0.) * 1.1)));
        vec2 p = vW.xz - uPools[i].xy; lit += vec3(.62, .022, .035) * uPools[i].w * exp(-dot(p, p) * .085);
    }
    float a = dark * uShade; vec4 gl = vec4(vec3(.012, .025, .035) * a, a); gl = seen + gl * (1. - seen.a); gl.rgb += lit * (1. - .8 * dark);
    gl_FragColor = gl;`
const GLOW_SHADER = 'varying vec2 vP; uniform float uGlow; void main() { float d = length(vP), a = pow(max(0., 1. - d), 2.6) * uGlow; gl_FragColor = vec4(vec3(.95, .02, .04) * a, a * .25);'
const RING_SHADER = `varying vec2 vP; uniform float uAge; uniform vec2 uSize, uAt; void main() {
    float d = length(vP * uSize - uAt), front = uAge * 3.4, w = sin((d - front) * 11.) * exp(-d * .55) * exp(-uAge * 1.7) * smoothstep(0., .25, front - d + .12);
    gl_FragColor = vec4(mix(vec3(.9, .03, .06), vec3(1.4), step(0., w)) * abs(w) * .75, abs(w) * .5);`

const plug = () => { const g = new T.Group(); g.add(block(.14, .34, .4, M.slot, 0, 0, 0), block(.16, .18, .2, M.frame, .1, 0, 0)); return g }

export function start(canvas, story, beats, tags) {
    const renderer = new T.WebGLRenderer({ canvas, antialias: true, alpha: true, powerPreference: 'low-power' })
    renderer.toneMapping = T.NeutralToneMapping; renderer.toneMappingExposure = 1.06
    renderer.shadowMap.enabled = true; renderer.shadowMap.type = T.PCFShadowMap; renderer.shadowMap.autoUpdate = false
    const scene = new T.Scene(), camera = new T.PerspectiveCamera(26, 1, .5, 120)

    // A studio for the steel and the drop to reflect: long soft lamps over a darker room.
    const sky = new T.Scene()
    sky.add(new T.Mesh(new T.SphereGeometry(20, 24, 12), new T.MeshBasicMaterial({ color: '#66757f', side: 1 })))
    for (const [w, h, x, y, z, v] of [[16, 5, 1, 14, 3, 7], [2.4, 14, -13, 5, 7, 6], [1.6, 10, 12, 4, 9, 5], [9, .8, 4, 3, 15, 3], [16, 3, 0, 7, -15, 3], [30, 30, 0, -14, 0, .22]]) {
        const p = new T.Mesh(new T.PlaneGeometry(w, h), new T.MeshBasicMaterial({ color: new T.Color(v, v * 1.01, v * 1.03), side: T.DoubleSide }))
        p.position.set(x, y, z); p.lookAt(0, 0, 0); sky.add(p)
    }
    const pm = new T.PMREMGenerator(renderer); scene.environment = pm.fromScene(sky, .015).texture; pm.dispose()
    const sun = new T.DirectionalLight('#fff6ea', 3), moon = new T.DirectionalLight('#8cc4ea', 0), fill = new T.HemisphereLight('#ffffff', '#7f929e', .5)
    sun.castShadow = true; moon.position.set(-9, 8, -7)
    sun.shadow.mapSize.set(2048, 2048); Object.assign(sun.shadow.camera, { left: -11, right: 11, top: 10, bottom: -8, near: 1, far: 34 })
    sun.shadow.bias = -.0006; sun.shadow.normalBias = .07; sun.shadow.radius = 7
    scene.add(sun, moon, fill)
    const DAY = new T.Color('#fff6ea'), LOW = new T.Color('#ff9d6b'), DARK = new T.Color('#7fb2d6')
    const ground = new T.Mesh(new T.PlaneGeometry(90, 90), new T.ShadowMaterial({ color: '#1b2d38', opacity: .3 }))
    ground.rotation.x = -Math.PI / 2; ground.receiveShadow = true; scene.add(ground)

    const mirror = new T.WebGLRenderTarget(4, 4, { type: T.HalfFloatType, generateMipmaps: true, minFilter: T.LinearMipmapLinearFilter }), below = new T.PerspectiveCamera()
    const F = { uMirror: { value: mirror.texture }, uRes: { value: new T.Vector2() }, uPolish: { value: .3 }, uShade: { value: 1 }, uBoxes: { value: [0, 1, 2].map(() => new T.Vector3()) }, uPools: { value: [0, 1, 2].map(() => new T.Vector4()) } }
    const polish = new T.Mesh(ground.geometry, light(F, FLOOR_SHADER)); polish.rotation.x = -Math.PI / 2; polish.position.y = .004; polish.renderOrder = 1; scene.add(polish)

    const box = container(), { roof, wall } = box.userData; scene.add(box)
    const drop = mesh(DROP, M.drop); scene.add(drop)
    const gauges = [-1.5, -1, -.5].map(gauge); box.add(...gauges)
    const plates = [...M.plates, M.own].map((m, i) => block(L - .42, .1, D - .4, m, 0, FLOOR + .06 + i * .125, 0)); box.add(...plates)
    const PLATE_TOP = FLOOR + .06 + 3 * .125 + .05
    const socket = plug(); socket.position.set(L / 2 + .02, .62, .3); box.add(socket)
    const wire = cable([[L / 2 + .1, .62, .3], [L / 2 + .5, .6, .32], [L / 2 + .8, .1, .9], [L / 2 + .62, .06, 2.3], [L / 2 + .8, .07, 3.6], [L / 2 + .78, .12, 4.3]]); scene.add(wire)
    const bridge = block(1, .16, .3, M.slot, 0, .08, 4.3); scene.add(bridge)

    // What the landing sets off: a ring on the top layer, a few small drops, and the light.
    const own = plates[3], ringU = { uAge: { value: 9 }, uSize: { value: new T.Vector2((L - .42) / 2, (D - .4) / 2) }, uAt: { value: new T.Vector2(.72, 0) } }
    const ring = new T.Mesh(new T.PlaneGeometry(L - .42, D - .4), light(ringU, RING_SHADER)); ring.rotation.x = -Math.PI / 2; ring.position.y = PLATE_TOP + .006; ring.renderOrder = 3; box.add(ring)
    const bits = Array.from({ length: 13 }, (_, i) => { const m = mesh(DROP, M.drop), a = i * 2.4; m.visible = false; m.userData = { a, out: .9 + (i * 7 % 5) * .22, up: 2.3 + (i * 5 % 7) * .27, r: .035 + (i * 3 % 4) * .017 }; scene.add(m); return m })
    const lamp = new T.PointLight('#ff2338', 0, 7, 1.6); scene.add(lamp)
    const halo = x => { const m = new T.Mesh(new T.PlaneGeometry(1, 1), light({ uGlow: U.glow }, GLOW_SHADER)); m.scale.setScalar(5.2); m.renderOrder = 2; m.position.x = x; scene.add(m); return m }
    const halos = [halo(0)]
    const spark = new T.MeshBasicMaterial({ color: '#ffffff' }), sparks = []
    const addSparks = x => { for (let i = 0; i < 3; i++) { const m = new T.Mesh(new T.SphereGeometry(.07, 12, 8), spark); m.userData = { x, i }; m.visible = false; scene.add(m); sparks.push(m) } }
    addSparks(0)

    // The other two services of the last picture. They are made when the page is idle.
    const others = []
    function makeOthers() {
        for (const [x, k] of [[-6.3, .86], [6.3, .94]]) {
            const g = container(); g.position.x = x; g.userData.wall.rotation.x = 1.572; g.userData.roof.visible = false
            g.add(...[...M.plates, M.own].map((m, i) => block(L - .42, .1, D - .4, m, 0, FLOOR + .06 + i * .125, 0)))
            const d = mesh(DROP, M.drop, .3, PLATE_TOP + R * k * .97, 0); d.scale.setScalar(R * k); g.add(d)
            const s = plug(); s.position.copy(socket.position); g.add(s)
            const c = wire.clone(); c.position.x = 0; c.visible = true; g.add(c)
            g.visible = false; g.userData.y = PLATE_TOP + R * k * .97; scene.add(g); others.push(g); halos.push(halo(x)); addSparks(x)
        }
        renderer.compile(scene, camera)
    }

    //        turn  tilt far  looking at
    const eye = [[-37, 17, 15.2, 0, 1.28, 0], [-16, 20, 18.5, 0, 1.75, .3], [12, 10, 11.2, -.35, 1.3, 0], [41, 22, 16.2, 1.1, .75, 1.5],
        [20, 24, 13, .1, 1, .35], [5, 9, 11.6, 0, 1.4, 0], [-17, 15, 29, .3, 1.1, 1]]
    const gone = new T.Vector3(), aim = new T.Vector3()
    let W = 0, HT = 0, phone = false, want = 0, at = 0, px = 0, py = 0, sx = 0, sy = 0, shown = true, last = 0, running = 0
    let sag = 0, sagV = 0, wasY = 9, arrive = 0, age = 9, glow = 0, jolt = 0, clock = 0, slow = 0, ratio = 0, touched = 0, nightWas = -1
    const inside = new T.Vector3()

    function pose(t, dt) {
        // Arrival: the crane sets the box down once, when the page opens.
        const drift = clamp(arrive / .82), land = drift * drift * (3 - 2 * drift)
        box.position.y = (1 - land) * 7; box.rotation.z = Math.sin(arrive * 9) * .035 * (1 - land)
        clock += dt; U.time.value = clock
        const [n0, n1] = phone ? [3.45, 3.75] : [3.32, 3.62], night = span(t, n0, n1), low = span(t, 2.6, n0 + .1)

        roof.position.set(0, H - .03 + span(t, .3, 1) * 4.6, -span(t, .3, 1) * 1.6); roof.rotation.x = -span(t, .3, 1) * .35; roof.visible = t < .99
        wall.rotation.x = span(t, .45, 1) * 1.572

        // The drop: painted on the wall, then a thing of its own, then the program inside.
        const out = span(t, 0, .4), up = span(t, .25, .85), fall = clamp((t - 4.25) / .5), rest = PLATE_TOP + R * .95
        const x = mix(.02, .72, up), hover = 4.3
        let y = mix(1.2, hover, up), z = mix(D / 2 + .09, 2.3, out); z = mix(z, 0, up)
        y = mix(y, rest, fall * fall)
        const v = dt ? (y - wasY) / dt : 0
        if (wasY > rest + .01 && y <= rest + .01) { sagV -= 3.6; age = 0; jolt = 1 }
        wasY = y; age += dt
        glow = fall >= 1 ? mix(glow, 1, 1 - Math.exp(-dt * 3.2)) : mix(glow, .16 * night, 1 - Math.exp(-dt * 9))
        if (!dt) glow = fall >= 1 ? 1 : .16 * night
        jolt *= Math.exp(-dt * 6)
        if (dt) { const n = Math.min(4, Math.ceil(dt / .008)), h = Math.min(dt, .032) / n; for (let i = 0; i < n; i++) { sagV += (-170 * sag - 6.5 * sagV) * h; sag += sagV * h } }
        const stretch = fall > 0 && fall < 1 ? clamp(-v * .016, 0, .2) : 0, q = 1 + stretch + sag, s = mix(R * 1.16, R, up)
        drop.scale.set(s / Math.sqrt(q), s * q, s / Math.sqrt(q) * mix(.3, 1, out))
        drop.position.set(x, y + (q - 1) * s * (fall >= 1 ? 1 : 0) + box.position.y, z)

        U.wob.value = Math.min(.05, .007 * up + Math.abs(sag) * .16 + Math.abs(sagV) * .006); U.glow.value = glow * (1 + .05 * Math.sin(clock * 2.1))

        // The light of the day: it moves, turns warm, and goes.
        const day = 1 - night
        sun.position.set(mix(8, -5, clamp(t / 3.6)), mix(9.5, 12, Math.sin(clamp(t / 3.6) * Math.PI)) - low * 3.4, 8.5)
        sun.color.copy(DAY).lerp(LOW, low * .8 * day).lerp(DARK, night); sun.intensity = mix(3.1, .34, night); moon.intensity = night * 1.5
        fill.intensity = mix(.5, .1, night); scene.environmentIntensity = mix(.8, .2, night); ground.material.opacity = mix(.27, .4, night)
        lamp.position.copy(drop.position); lamp.position.y += .5; lamp.position.z += .75; lamp.intensity = glow * night * 15
        F.uPolish.value = mix(.13, .7, night); F.uShade.value = mix(.8, 1, night)
        F.uBoxes.value[0].set(0, 0, clamp(1 - box.position.y / 3)); F.uPools.value[0].set(drop.position.x, 1.9, 0, glow * night * .5)
        ringU.uAge.value = age; ring.visible = age < 2.6 && fall >= 1
        bits.forEach(m => { const o = m.userData, s = age, h = PLATE_TOP + .1 + o.up * s - 5.2 * s * s; m.visible = fall >= 1 && h > PLATE_TOP + .02 && s < 2; if (m.visible) { m.position.set(.72 + Math.cos(o.a) * (.42 + o.out * s), h, Math.sin(o.a) * (.42 + o.out * s) * .8); m.scale.setScalar(o.r) } })
        halos[0].position.copy(drop.position); halos.forEach((h, i) => { h.quaternion.copy(camera.quaternion); if (i) { const o = others[i - 1]; h.visible = o.visible; h.position.set(o.position.x + .3, o.position.y + o.userData.y + .2, 0) } })

        const g = span(t, 1.25, 1.85), use = span(t, 4.72, 5)
        gauges.forEach((o, i) => { o.visible = g > .01; o.scale.y = Math.max(.01, g); o.userData.set([.52, .34, .2][i] * use, mix(1.02, [.78, .6, .44][i], span(t, 1.55 + i * .1, 1.95 + i * .1))) })
        socket.visible = t > 2.05; socket.scale.setScalar(Math.max(.01, span(t, 2.05, 2.35)))
        wire.userData.grow(span(t, 2.25, 2.9))
        const b = span(t, 2.6, 3), far = span(t, 5.15, 5.9); bridge.visible = b > .01
        bridge.scale.x = Math.max(.01, mix(3.2 * b, 17.5, far)); bridge.position.x = mix(L / 2 + .3, .6, far)
        plates.forEach((o, i) => { const k = span(t, 3.02 + i * .17, 3.42 + i * .17); o.visible = k > .005; o.position.z = (1 - k) * 6.5; o.position.y = FLOOR + .06 + i * .125 + Math.sin(k * Math.PI) * .25 })
        others.forEach((o, i) => { const k = span(t, 5.1 + i * .12, 5.75 + i * .12); o.visible = k > .005; o.position.y = (1 - k) * 9; F.uBoxes.value[i + 1].set(o.position.x, 0, o.visible ? k : 0); F.uPools.value[i + 1].set(o.position.x + .3, 1.9, 0, o.visible ? k * k * .5 * glow : 0) })
        // What travels in the cables.
        spark.color.set(night > .5 ? '#ff5a62' : '#ffffff').multiplyScalar(night > .5 ? 2.2 : 1.6)
        sparks.forEach(m => { const o = m.userData, k = (clock * .32 + o.i / 3 + (o.x ? .17 : 0)) % 1; m.visible = o.x ? others.length > 1 && t > 5.7 : t > 2.85; if (m.visible) { wire.userData.line.getPointAt(o.i % 2 ? 1 - k : k, m.position); m.position.x += o.x; m.position.y += .02 } })

        const i = clamp(Math.floor(t), 0, eye.length - 2), k = ease(t - i), e = eye[i].map((a, j) => mix(a, eye[i + 1][j], k))
        const mid = Math.sin(k * Math.PI), turn = (e[0] + sx * 6) * Math.PI / 180, tilt = (e[1] + mid * 2 - sy * 3) * Math.PI / 180
        const r = e[2] * (1 + .06 * mid) * Math.max(W < 1240 && !phone ? 1.1 : 1, (phone ? 1.02 : W < 1240 ? 1.85 : 1.5) / (W / HT)) * (phone ? Math.max(1, W / HT / .56) * mix(1, mix(1.22, .98, clamp((HT / W - 1.9) / .26)), 1 - clamp(t)) * (t > 5 ? mix(1, 1.42, t - 5) : 1) : 1)
        aim.set(e[3], e[4], e[5])
        camera.position.set(aim.x + Math.sin(turn) * Math.cos(tilt) * r, aim.y + Math.sin(tilt) * r, aim.z + Math.cos(turn) * Math.cos(tilt) * r)
        if (jolt > .01) camera.position.y += Math.sin(clock * 46) * jolt * .05
        camera.lookAt(aim)
        below.position.set(camera.position.x, -camera.position.y, camera.position.z); below.lookAt(aim.x, -aim.y, aim.z)
        const first = 1 - clamp(t), wide = ease(t - 5)
        camera.setViewOffset(W, HT, phone ? 0 : -W * mix(mix(.17, .15, first), .02, wide), HT * (phone ? mix(.2, HT / W > 2 ? .045 : .02, first) : mix(0, -.13, first + wide)), W, HT)

        camera.updateMatrixWorld(); below.projectionMatrix.copy(camera.projectionMatrix); below.projectionMatrix.elements[9] *= -1; below.projectionMatrixInverse.copy(below.projectionMatrix).invert()
        if (Math.abs(night - nightWas) > .002) { nightWas = night; story.style.setProperty('--night', night.toFixed(3)); story.classList.toggle('dark', night > .5) }

        // Words that belong to things.
        const tight = W < 1240
        const spots = {
            memory: [tight ? -1.62 : -1.5, 2.44, -.95], cpu: [-1, tight ? .56 : 2.44, -.95], procs: [tight ? -.36 : -.5, 2.44, -.95], address: [L / 2 + .2, .95, .3], bridge: [L / 2 + .3, .2, 4.3],
            layers: [-1.79, FLOOR + .18, D / 2 - .2], own: [1.79, FLOOR + .45, D / 2 - .2], one: [.72, PLATE_TOP + R * 2.9, 0], web: [-6.3, H + .1, 0], api: [0, H + .1, 0], db: [6.3, H + .1, 0],
        }
        for (const [name, el, from, to] of tags) {
            const on = t > from && t < to
            el.classList.toggle('on', on)
            if (on) { gone.set(...spots[name]).project(camera); el.style.transform = `translate(${((gone.x + 1) * W / 2).toFixed(1)}px,${((1 - gone.y) * HT / 2).toFixed(1)}px) translate(-50%,-100%)` }
        }
    }

    // Draws the mirror first, small, then the picture.
    function draw() {
        renderer.shadowMap.needsUpdate = true
        ground.visible = polish.visible = false; renderer.setRenderTarget(mirror); renderer.clear(); renderer.render(scene, below)
        ground.visible = polish.visible = true; renderer.setRenderTarget(null); renderer.render(scene, camera)
    }
    function sharp(r) {
        ratio = r; renderer.setPixelRatio(r); renderer.setSize(W, HT, false); renderer.getDrawingBufferSize(F.uRes.value)
        mirror.setSize(Math.ceil(F.uRes.value.x * .4), Math.ceil(F.uRes.value.y * .4))
    }
    function size() {
        W = canvas.clientWidth; HT = canvas.clientHeight; if (!W || !HT) return
        phone = W < 820 && W < HT * 1.15; story.classList.toggle('tall', phone)
        sharp(ratio || Math.min(devicePixelRatio || 1, 1.75)); camera.aspect = W / HT; camera.updateProjectionMatrix(); scroll()
    }
    function scroll() {
        // Each beat has its picture when it is in the middle of the window, and holds it for a while.
        touched = performance.now()
        const mid = innerHeight / 2, c = beats.map(b => { const r = b.getBoundingClientRect(); return r.top + r.height / 2 })
        c[0] = Math.min(c[0], mid - scrollY)
        let i = 0; while (i < c.length - 2 && c[i + 1] < mid) i++
        const f = clamp((mid - c[i]) / (c[i + 1] - c[i]))
        want = i + clamp((f - .14) / .72)
        wake()
    }
    function frame(now) {
        if (!shown || document.hidden) { running = 0; return }
        // Nobody is moving anything: half the pictures, and after a while none.
        const rest = now - touched, calm = rest > 2500 && Math.abs(want - at) < .001 && arrive >= 1
        if (calm && now - last < 30) { running = requestAnimationFrame(frame); return }
        const gap = now - last, dt = Math.min(.05, Math.max(.001, gap / 1000 || .016)); last = now
        // A slow machine gets a less sharp picture before it gets a jerky one.
        if (!calm && arrive >= 1) { slow = slow * .95 + (gap > 24 ? .05 : 0); if (slow > .5 && ratio > .75) { slow = 0; sharp(Math.max(.75, ratio * .8)) } }
        const k = 1 - Math.exp(-dt * 6)
        at += (want - at) * k; sx += (px - sx) * k * .5; sy += (py - sy) * k * .5
        if (arrive < 1) { const was = arrive; arrive = Math.min(1, arrive + dt / 1.5); if (was < .82 && arrive >= .82) { jolt = .7; sagV -= 1.6 } }
        pose(at, dt); draw()
        running = rest < 25000 ? requestAnimationFrame(frame) : 0
    }
    function wake() { if (!running && shown) { last = performance.now(); running = requestAnimationFrame(frame) } }

    new ResizeObserver(size).observe(canvas)
    addEventListener('scroll', scroll, { passive: true })
    if (matchMedia('(hover: hover)').matches) addEventListener('pointermove', e => { px = e.clientX / innerWidth * 2 - 1; py = e.clientY / innerHeight * 2 - 1; touched = performance.now(); wake() }, { passive: true })
    document.addEventListener('visibilitychange', wake)
    new IntersectionObserver(([e]) => { shown = e.isIntersecting; if (shown) scroll() }).observe(canvas)
    size(); at = want; if (at > .2) arrive = 1; if (at > 4.8) { wasY = 0; glow = 1 }
    ;(window.requestIdleCallback || setTimeout)(() => { makeOthers(); wake() })
}
