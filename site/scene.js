// The 3D part of the page. It draws only when something moved, and only while it is on screen.
import * as T from './vendor/three-0.188.0.min.js'

const L = 4, D = 2.3, H = 2.7, FLOOR = .16, R = .62
const INK = '#16222b', RED = '#d3142f'
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x))
const ease = x => { x = clamp(x); return x * x * (3 - 2 * x) }
const span = (t, a, b) => ease((t - a) / (b - a))
const mix = (a, b, k) => a + (b - a) * k

const metal = (color, o = {}) => new T.MeshStandardMaterial({ color, roughness: .42, metalness: .1, ...o })
const M = {
    light: metal('#dce3e8', { side: T.DoubleSide }), dark: metal('#76848f', { side: T.DoubleSide }),
    roof: metal('#f3f6f8', { side: T.DoubleSide }), frame: metal('#cfd8de'), darkFrame: metal('#5c6b78'),
    rod: metal('#aab7c1', { roughness: .3, metalness: .7 }), slot: metal('#2b3842', { roughness: .8, metalness: 0 }),
    fill: metal('#f3f6f8', { roughness: .4, metalness: 0 }), cable: metal(INK, { roughness: .55, metalness: 0 }),
    plates: ['#75868f', '#93a4b0', '#b4c1ca'].map(c => metal(c, { roughness: .6, metalness: .1 })),
    own: new T.MeshPhysicalMaterial({ color: '#ffffff', roughness: .15, transparent: true, opacity: .72, clearcoat: 1 }),
    drop: new T.MeshPhysicalMaterial({ color: RED, roughness: .24, clearcoat: 1, clearcoatRoughness: .06 }),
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
    g.setAttribute('position', new T.BufferAttribute(new Float32Array(p), 3)); g.computeVertexNormals()
    return g
}

// The logo's own outline, turned round its axis.
function dropShape() {
    const b = (t, a, c, d, e) => (1 - t) ** 3 * a + 3 * (1 - t) ** 2 * t * c + 3 * (1 - t) * t * t * d + t ** 3 * e
    const pts = []
    for (let i = 0; i <= 40; i++) { const t = i / 40; pts.push(new T.Vector2(b(t, 0, 7, 42, 42) / 42, (79 - b(t, 6, 24, 52, 79)) / 42)) }
    for (let i = 1; i <= 24; i++) { const a = i / 24 * Math.PI / 2; pts.push(new T.Vector2(Math.max(0, Math.cos(a)), -Math.sin(a))) }
    return new T.LatheGeometry(pts.reverse(), 72)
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
    const fill = block(.16, 1, .07, M.fill, 0, 0, .03), stop = block(.4, .07, .14, M.drop, 0, 0, .04)
    g.add(fill, stop); g.position.set(x, .98, -D / 2 + .2)
    g.userData = { set(level, limit) { const l = Math.max(.02, level) * h; fill.scale.y = l; fill.position.y = l / 2; stop.position.y = limit * h } }
    return g
}

function cable(points) {
    const g = new T.TubeGeometry(new T.CatmullRomCurve3(points.map(p => new T.Vector3(...p)), false, 'centripetal'), 64, .055, 10)
    const m = mesh(g, M.cable), all = g.index.count
    m.userData.grow = k => { m.visible = k > .01; g.setDrawRange(0, Math.floor(all * clamp(k) / 60) * 60) }
    return m
}
const plug = () => { const g = new T.Group(); g.add(block(.14, .34, .4, M.slot, 0, 0, 0), block(.16, .18, .2, M.frame, .1, 0, 0)); return g }

export function start(canvas, story, beats, tags) {
    const renderer = new T.WebGLRenderer({ canvas, antialias: true, alpha: true, powerPreference: 'low-power' })
    renderer.toneMapping = T.NeutralToneMapping; renderer.toneMappingExposure = 1.02
    renderer.shadowMap.enabled = true; renderer.shadowMap.type = T.PCFShadowMap
    const scene = new T.Scene(), camera = new T.PerspectiveCamera(26, 1, .5, 120)

    // Something for the steel and the drop to reflect: an overcast sky with a few long lamps in it.
    const sky = new T.Scene()
    sky.add(new T.Mesh(new T.SphereGeometry(20, 24, 12), new T.MeshBasicMaterial({ color: '#8797a3', side: 1 })))
    for (const [w, h, x, y, z, v] of [[14, 5, 0, 14, 2, 5], [3, 12, -13, 5, 7, 3.4], [2, 9, 12, 4, 9, 2.6], [10, 1, 4, 3, 15, 2.4]]) {
        const p = new T.Mesh(new T.PlaneGeometry(w, h), new T.MeshBasicMaterial({ color: new T.Color(v, v, v), side: T.DoubleSide }))
        p.position.set(x, y, z); p.lookAt(0, 0, 0); sky.add(p)
    }
    const pm = new T.PMREMGenerator(renderer); scene.environment = pm.fromScene(sky, .02).texture; scene.environmentIntensity = .78; pm.dispose()
    const sun = new T.DirectionalLight('#fffaf2', 3.3); sun.position.set(6, 13, 8.5); sun.castShadow = true
    sun.shadow.mapSize.set(2048, 2048); Object.assign(sun.shadow.camera, { left: -11, right: 11, top: 10, bottom: -8, near: 1, far: 34 })
    sun.shadow.bias = -.0006; sun.shadow.normalBias = .07; sun.shadow.radius = 4
    scene.add(sun, new T.HemisphereLight('#ffffff', '#6d7f8c', .55))
    const ground = new T.Mesh(new T.PlaneGeometry(90, 90), new T.ShadowMaterial({ color: '#22313c', opacity: .34 }))
    ground.rotation.x = -Math.PI / 2; ground.receiveShadow = true; scene.add(ground)

    const box = container(), { roof, wall } = box.userData; scene.add(box)
    const drop = mesh(DROP, M.drop); scene.add(drop)
    const gauges = [-1.5, -1, -.5].map(gauge); box.add(...gauges)
    const plates = [...M.plates, M.own].map((m, i) => block(L - .42, .1, D - .4, m, 0, FLOOR + .06 + i * .125, 0)); box.add(...plates)
    const PLATE_TOP = FLOOR + .06 + 3 * .125 + .05
    const socket = plug(); socket.position.set(L / 2 + .02, .62, .3); box.add(socket)
    const wire = cable([[L / 2 + .1, .62, .3], [L / 2 + .5, .6, .32], [L / 2 + .8, .1, .9], [L / 2 + .62, .06, 2.3], [L / 2 + .8, .07, 3.6], [L / 2 + .78, .12, 4.3]]); scene.add(wire)
    const bridge = block(1, .16, .3, M.slot, 0, .08, 4.3); scene.add(bridge)

    // The other two services of the last picture. They are made when the page is idle.
    const others = []
    function makeOthers() {
        for (const [x, k] of [[-6.3, .86], [6.3, .94]]) {
            const g = container(); g.position.x = x; g.userData.wall.rotation.x = 1.62; g.userData.roof.visible = false
            g.add(...[...M.plates, M.own].map((m, i) => block(L - .42, .1, D - .4, m, 0, FLOOR + .06 + i * .125, 0)))
            const d = mesh(DROP, M.drop, .3, PLATE_TOP + R * k * .97, 0); d.scale.setScalar(R * k); g.add(d)
            const s = plug(); s.position.copy(socket.position); g.add(s)
            const c = wire.clone(); c.position.x = 0; c.visible = true; g.add(c)
            g.visible = false; scene.add(g); others.push(g)
        }
        dirty = true
    }

    //        turn  tilt far  looking at
    const eye = [[-37, 21, 15.2, 0, 1.28, 0], [-20, 22, 18.5, 0, 1.75, .3], [9, 13, 11.6, -.35, 1.3, 0], [38, 25, 16.5, 1.1, .75, 1.5],
        [15, 27, 13.2, .1, 1, .35], [7, 13, 12.4, 0, 1.35, 0], [-20, 24, 29, .3, .9, 1]]
    const gone = new T.Vector3(), aim = new T.Vector3()
    let W = 0, HT = 0, phone = false, want = 0, at = 0, px = 0, py = 0, sx = 0, sy = 0, dirty = true, shown = true, last = 0, running = 0
    let sag = 0, sagV = 0, wasY = 9, arrive = 0

    function pose(t, dt) {
        // Arrival: the crane sets the box down once, when the page opens.
        const land = 1 - (1 - arrive) ** 3
        box.position.y = (1 - land) * 7

        roof.position.set(0, H - .03 + span(t, .3, 1) * 4.6, -span(t, .3, 1) * 1.6); roof.rotation.x = -span(t, .3, 1) * .35; roof.visible = t < .99
        wall.rotation.x = span(t, .45, 1) * 1.62

        // The drop: painted on the wall, then a thing of its own, then the program inside.
        const out = span(t, 0, .4), up = span(t, .25, .85), fall = clamp((t - 4.25) / .5), rest = PLATE_TOP + R * .95
        const x = mix(.02, .72, up), hover = 4.3
        let y = mix(1.2, hover, up), z = mix(D / 2 + .09, 2.3, out); z = mix(z, 0, up)
        y = mix(y, rest, fall * fall)
        const v = dt ? (y - wasY) / dt : 0
        if (wasY > rest + .01 && y <= rest + .01) sagV -= 3.4
        wasY = y
        if (dt) { const n = Math.min(4, Math.ceil(dt / .008)), h = Math.min(dt, .032) / n; for (let i = 0; i < n; i++) { sagV += (-190 * sag - 11 * sagV) * h; sag += sagV * h } }
        const stretch = fall > 0 && fall < 1 ? clamp(-v * .012, 0, .14) : 0, q = 1 + stretch + sag, s = mix(R * 1.16, R, up)
        drop.scale.set(s / Math.sqrt(q), s * q, s / Math.sqrt(q) * mix(.3, 1, out))
        drop.position.set(x, y + (q - 1) * s * (fall >= 1 ? 1 : 0) + box.position.y, z)

        const g = span(t, 1.25, 1.85), use = span(t, 4.72, 5)
        gauges.forEach((o, i) => { o.visible = g > .01; o.scale.y = Math.max(.01, g); o.userData.set([.52, .34, .2][i] * use, mix(1.02, [.78, .6, .44][i], span(t, 1.55 + i * .1, 1.95 + i * .1))) })
        socket.visible = t > 2.05; socket.scale.setScalar(Math.max(.01, span(t, 2.05, 2.35)))
        wire.userData.grow(span(t, 2.25, 2.9))
        const b = span(t, 2.6, 3), far = span(t, 5.15, 5.9); bridge.visible = b > .01
        bridge.scale.x = Math.max(.01, mix(3.2 * b, 17.5, far)); bridge.position.x = mix(L / 2 + .3, .6, far)
        plates.forEach((o, i) => { const k = span(t, 3.02 + i * .17, 3.42 + i * .17); o.visible = k > .005; o.position.z = (1 - k) * 6.5; o.position.y = FLOOR + .06 + i * .125 + Math.sin(k * Math.PI) * .25 })
        others.forEach((o, i) => { const k = span(t, 5.1 + i * .12, 5.75 + i * .12); o.visible = k > .005; o.position.y = (1 - k) * 9 })

        const i = clamp(Math.floor(t), 0, eye.length - 2), k = ease(t - i), e = eye[i].map((a, j) => mix(a, eye[i + 1][j], k))
        const turn = (e[0] + sx * 5) * Math.PI / 180, tilt = (e[1] - sy * 3) * Math.PI / 180
        const r = e[2] * Math.max(1, (phone ? 1.02 : 1.5) / (W / HT)) * (phone && t > 5 ? mix(1, 1.5, t - 5) : 1)
        aim.set(e[3], e[4], e[5])
        camera.position.set(aim.x + Math.sin(turn) * Math.cos(tilt) * r, aim.y + Math.sin(tilt) * r, aim.z + Math.cos(turn) * Math.cos(tilt) * r)
        camera.lookAt(aim)
        const first = 1 - clamp(t), wide = ease(t - 5)
        camera.setViewOffset(W, HT, phone ? 0 : -W * mix(mix(.17, .15, first), .02, wide), HT * (phone ? mix(.2, -.02, first) : mix(0, -.13, first + wide)), W, HT)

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

    function size() {
        W = canvas.clientWidth; HT = canvas.clientHeight; phone = W < 820
        renderer.setPixelRatio(Math.min(devicePixelRatio || 1, 1.75)); renderer.setSize(W, HT, false)
        camera.aspect = W / HT; camera.updateProjectionMatrix(); scroll()
    }
    function scroll() {
        // Each beat has its picture when it is in the middle of the window, and holds it for a while.
        const mid = innerHeight / 2, c = beats.map(b => { const r = b.getBoundingClientRect(); return r.top + r.height / 2 })
        c[0] = Math.min(c[0], mid - scrollY)
        let i = 0; while (i < c.length - 2 && c[i + 1] < mid) i++
        const f = clamp((mid - c[i]) / (c[i + 1] - c[i]))
        want = i + clamp((f - .14) / .72)
        wake()
    }
    function frame(now) {
        const dt = Math.min(.05, (now - last) / 1000 || .016); last = now
        if (!shown || document.hidden) { running = 0; return }
        const k = 1 - Math.exp(-dt * 7)
        at += (want - at) * k; sx += (px - sx) * k * .6; sy += (py - sy) * k * .6
        if (arrive < 1) arrive = Math.min(1, arrive + dt / 1.1)
        const busy = Math.abs(want - at) > .0004 || Math.abs(px - sx) + Math.abs(py - sy) > .002 || arrive < 1 || Math.abs(sag) + Math.abs(sagV) > .002
        pose(at, dt); renderer.render(scene, camera)
        if (busy || dirty) { dirty = false; running = requestAnimationFrame(frame) } else running = 0
    }
    function wake() { if (!running && shown) { last = performance.now(); running = requestAnimationFrame(frame) } }

    new ResizeObserver(size).observe(canvas)
    addEventListener('scroll', scroll, { passive: true })
    if (matchMedia('(hover: hover)').matches) addEventListener('pointermove', e => { px = e.clientX / innerWidth * 2 - 1; py = e.clientY / innerHeight * 2 - 1; wake() }, { passive: true })
    document.addEventListener('visibilitychange', wake)
    new IntersectionObserver(([e]) => { shown = e.isIntersecting; if (shown) scroll() }).observe(canvas)
    size(); at = want; if (at > .2) arrive = 1
    ;(window.requestIdleCallback || setTimeout)(() => { makeOthers(); wake() })
}
