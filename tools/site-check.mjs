// Opens the web page in a real browser, without a window, and looks for faults.
// Usage, in the repository: node tools/site-check.mjs [PICTURE-FOLDER]     Needs Node 22 or newer, and Edge or Chrome ($BROWSER names another).
import { spawn } from 'node:child_process'; import fs from 'node:fs'; import http from 'node:http'; import os from 'node:os'; import { createHash } from 'node:crypto'; import path from 'node:path'
const root = path.resolve('site'), pics = process.argv[2], wait = ms => new Promise(r => setTimeout(r, ms))
const types = { html: 'text/html; charset=utf-8', js: 'text/javascript', css: 'text/css', svg: 'image/svg+xml', webp: 'image/webp', png: 'image/png', woff2: 'font/woff2' }
const server = http.createServer((q, r) => {
    let f = path.join(root, decodeURIComponent(q.url.split('?')[0]).replace(/^\/bloody-container/, ''))
    if (fs.existsSync(f) && fs.statSync(f).isDirectory()) f = path.join(f, 'index.html')
    if (!q.url.startsWith('/bloody-container/') || !f.startsWith(root) || !fs.existsSync(f)) { r.writeHead(404); return r.end() }
    r.writeHead(200, { 'content-type': types[f.split('.').pop()] ?? 'text/plain' }); fs.createReadStream(f).pipe(r)
}).listen(0, '127.0.0.1')
await new Promise(r => server.on('listening', r))
const site = `http://127.0.0.1:${server.address().port}/bloody-container/`
const app = [process.env.BROWSER, 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', 'C:/Program Files/Microsoft/Edge/Application/msedge.exe', 'C:/Program Files/Google/Chrome/Application/chrome.exe',
    '/usr/bin/google-chrome', '/usr/bin/chromium', '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'].find(f => f && fs.existsSync(f))
if (!app) { console.log('no browser found'); process.exit(1) }

let good = 0, bad = 0
const check = (name, ok, seen = '') => { ok ? good++ : (bad++, console.log('FAIL', name, typeof seen === 'string' ? seen : JSON.stringify(seen))) }

async function browser(flags = []) {
    const home = fs.mkdtempSync(path.join(os.tmpdir(), 'site-check-'))
    const child = spawn(app, ['--headless=new', '--remote-debugging-port=0', '--user-data-dir=' + home, '--hide-scrollbars', '--no-first-run', '--disable-features=CalculateNativeWinOcclusion', '--disable-backgrounding-occluded-windows', ...flags, 'about:blank'], { stdio: 'ignore' })
    const file = path.join(home, 'DevToolsActivePort'); for (let i = 0; i < 150 && !fs.existsSync(file); i++) await wait(100)
    await wait(200); const port = fs.readFileSync(file, 'utf8').split('\n')[0]
    let page; for (let i = 0; i < 50 && !page; i++) { page = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(t => t.type === 'page'); await wait(50) }
    const ws = new WebSocket(page.webSocketDebuggerUrl); await new Promise(r => ws.onopen = r)
    const b = { log: [], outside: [] }, open = {}; let n = 0
    ws.onmessage = ({ data }) => {
        const m = JSON.parse(data), p = m.params
        if (m.id) { open[m.id](m.result ?? m.error); delete open[m.id] }
        else if (m.method === 'Runtime.exceptionThrown') b.log.push(p.exceptionDetails.exception?.description ?? p.exceptionDetails.text)
        else if (m.method === 'Runtime.consoleAPICalled' && /error|warning/.test(p.type)) b.log.push(p.args.map(a => a.value ?? a.description).join(' '))
        else if (m.method === 'Log.entryAdded' && /error|warning/.test(p.entry.level)) b.log.push(p.entry.text)
        else if (m.method === 'Network.requestWillBeSent' && !/^(data|blob|about):/.test(p.request.url) && !p.request.url.startsWith(site)) b.outside.push(p.request.url)
    }
    b.send = (method, params = {}) => new Promise(r => { open[++n] = r; ws.send(JSON.stringify({ id: n, method, params })) })
    b.run = async code => { const r = await b.send('Runtime.evaluate', { expression: code, awaitPromise: true, returnByValue: true }); if (r.exceptionDetails) throw Error(r.exceptionDetails.exception?.description ?? r.exceptionDetails.text); return r.result.value }
    b.size = (width, height) => b.send('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 1, mobile: Math.min(width, height) < 500 })
    // After half a minute Edge can put another page in front. A page that is hidden draws nothing and does not scroll.
    b.go = async (to = '', ms = 1200) => { await b.send('Page.bringToFront'); await b.send('Page.navigate', { url: site + to }); await wait(ms) }
    b.picture = async name => { if (!pics) return; fs.mkdirSync(pics, { recursive: true }); fs.writeFileSync(path.join(pics, name + '.png'), Buffer.from((await b.send('Page.captureScreenshot')).data, 'base64')) }
    b.end = async () => { b.send('Browser.close'); await new Promise(r => { child.on('exit', r); setTimeout(r, 4000) }); try { fs.rmSync(home, { recursive: true, force: true, maxRetries: 5 }) } catch {} }
    for (const d of ['Page', 'Runtime', 'Log', 'Network']) await b.send(d + '.enable')
    return b
}

// Text against every colour that can be behind it. Large text may have 3:1, the rest needs 4.5:1.
const CONTRAST = `(() => {
    const nums = s => { const m = s.match(/[\\d.]+/g).map(Number); return [m[0], m[1], m[2], m[3] ?? 1] }
    const lum = c => { const [r, g, b] = c.map(v => (v /= 255) <= .03928 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4); return .2126 * r + .7152 * g + .0722 * b }
    const ratio = (a, b) => { a = lum(a); b = lum(b); return (Math.max(a, b) + .05) / (Math.min(a, b) + .05) }
    const poor = [], walk = document.createTreeWalker(document.body, 4); let n = 0
    while (walk.nextNode()) {
        const e = walk.currentNode.parentElement, words = walk.currentNode.data.trim(); if (!words || e.closest('script, style, noscript') || !e.checkVisibility()) continue
        const own = getComputedStyle(e); let behind
        for (let b = e; b && !behind; b = b.parentElement) {
            const c = getComputedStyle(b)
            if (nums(c.backgroundColor)[3] > .99) behind = [nums(c.backgroundColor)]
            else if (c.backgroundImage.includes('gradient')) behind = c.backgroundImage.match(/rgba?\\([^)]*\\)/g).map(nums)
            else if (b.matches('.live .beat')) behind = b.matches('.n') ? [[36, 65, 79], [11, 22, 29]] : [[195, 208, 216], [255, 255, 255]]
        }
        const size = parseFloat(own.fontSize), need = size >= 24 || size >= 18.6 && own.fontWeight >= 700 ? 3 : 4.5
        const r = Math.min(...(behind ?? [[255, 255, 255]]).map(b => ratio(nums(own.color).slice(0, 3), b.slice(0, 3)))); n++
        if (r < need) poor.push(r.toFixed(2) + ' ' + words.slice(0, 40))
    }
    return { n, poor }
})()`
const WIDE = `(() => { const w = document.documentElement.clientWidth; return { by: document.documentElement.scrollWidth - w, who: [...document.querySelectorAll('body *')].filter(e => e.getBoundingClientRect().right > w + 1 && !e.closest('pre, .scroll, .sky, .hold, .app')).slice(0, 3).map(e => e.tagName + '.' + e.className) } })()`
const jump = (b, n) => b.run(`scrollTo({ top: (() => { const r = document.querySelectorAll('.beat')[${n}].getBoundingClientRect(); return scrollY + r.top + r.height / 2 - innerHeight / 2 })(), behavior: 'instant' })`)
const night = `+getComputedStyle(document.querySelector('.story')).getPropertyValue('--night')`
const drawn = `(() => { const c = document.querySelector('canvas'), x = document.createElement('canvas').getContext('2d'); x.canvas.width = x.canvas.height = 60; return new Promise(r => requestAnimationFrame(() => { const g = c.getContext('webgl2'); r(!!g && !g.isContextLost() && c.width > 0) })) })()`
const pages = ['', 'licences.html', ...fs.readdirSync(path.join(root, 'docs')).filter(f => f.endsWith('.html')).map(f => 'docs/' + f)]

// Links and pictures, without a browser.
for (const p of pages) {
    const file = path.join(root, p || 'index.html')
    for (const [, l] of fs.readFileSync(file, 'utf8').matchAll(/ (?:href|src)="([^"]*)"/g)) {
        if (/^(https?|mailto):/.test(l)) continue
        const [f, h] = l.replace(/\?v=\w{8}$/, '').split('#'); let to = f ? path.join(path.dirname(file), f) : file; if (fs.existsSync(to) && fs.statSync(to).isDirectory()) to = path.join(to, 'index.html')
        check(`link in ${p || 'the front page'}`, fs.existsSync(to) && (!h || fs.readFileSync(to, 'utf8').includes(`id="${h}"`)), l)
    }
}

const b = await browser()
await b.size(1440, 900); await b.go()
check('the 3D scene starts', await b.run(`document.documentElement.classList.contains('ready')`))
for (const [w, h] of [[360, 740], [390, 844], [768, 1024], [720, 450], [800, 600], [844, 390], [1024, 768], [1440, 900], [1920, 1080], [2560, 1080]]) {
    await b.size(w, h); await wait(250); const o = await b.run(WIDE); check(`nothing sticks out at ${w} x ${h}`, o.by <= 0 && !o.who.length, o)
    if (pics) for (const n of [0, 2, 5]) { await jump(b, n); await wait(1500); await b.picture(`${w}x${h}-${n}`) }
}
await b.size(1440, 900)
for (const p of pages) {
    await b.go(p, p ? 350 : 1200); const c = await b.run(CONTRAST); check(`contrast on ${p || 'the front page'}`, c.n > 5 && !c.poor.length, c)
    if (p) for (const w of [360, 1440]) { await b.size(w, 800); await wait(80); const o = await b.run(WIDE); check(`${p} at ${w}`, o.by <= 0 && !o.who.length, o) }
    await b.size(1440, 900)
}

// A browser that kept old files must not mix them with a new page, so each file is asked for by what is in it.
for (const f of fs.readdirSync(root, { recursive: true }).filter(f => f.endsWith('.html'))) {
    const old = [...fs.readFileSync(path.join(root, f), 'utf8').matchAll(/ (?:href|src)="([^":?#]+\.(?:css|js|webp|png|svg))(?:\?v=(\w+))?"/g)].filter(([, l, v]) => { const at = path.join(root, path.dirname(f), l), b = fs.readFileSync(at); return createHash('sha256').update(/\.(js|css|svg)$/.test(at) ? b.toString().replaceAll('\r', '') : b).digest('hex').slice(0, 8) !== v }).map(m => m[1])
    check('files are asked for by what is in them in ' + f, !old.length, old)
}
await b.size(1536, 730); await b.go()
const seen = await b.run(`(() => { const out = []; for (const p of document.querySelectorAll('.picks button')) { p.click(); const on = [...document.querySelectorAll('.stage figure')].filter(f => f.classList.contains('on')); out.push(on.length === 1 && on[0].dataset.shot === p.dataset.shot && document.querySelectorAll('.picks [aria-pressed=true]').length === 1 && on[0].getBoundingClientRect().height <= innerHeight) } return out })()`)
check('each button shows its screen of the app, and it fits the window', seen.length === 6 && seen.every(Boolean), seen)
await b.size(1440, 900)

// Rough treatment.
await b.go(); await jump(b, 5); await wait(1800); check('it is night at the fifth picture', await b.run(night) === 1)
await jump(b, 1); await wait(1800); check('and day again on the way back', await b.run(night) === 0)
for (let i = 0; i < 24; i++) { await b.size(500 + i * 53 % 900, 420 + i * 37 % 500); await b.run(`scrollTo({ top: ${i * 977 % 9000}, behavior: 'instant' })`); await wait(35) }
await b.size(1440, 900); await wait(500)
check('resizing while scrolling', await b.run(`(() => { const c = document.querySelector('canvas'); return Math.abs(c.width / c.height - 1440 / 900) < .01 })()`) && await b.run(drawn))
// The mean colour of the scene, taken right after it is drawn.
const colour = `(async () => { const x = document.createElement('canvas').getContext('2d', { willReadFrequently: true }); x.canvas.width = x.canvas.height = 40
    for (let tries = 0; tries < 90; tries++) {
        dispatchEvent(new PointerEvent('pointermove', { clientX: innerWidth / 2, clientY: innerHeight / 2 })); await new Promise(requestAnimationFrame); x.clearRect(0, 0, 40, 40); x.drawImage(document.querySelector('canvas'), 0, 0, 40, 40)
        const d = x.getImageData(0, 0, 40, 40).data, s = [0, 0, 0, 0]; for (let i = 0; i < d.length; i++) s[i % 4] += d[i] / 1600; if (s[3] > 0) return s.map(Math.round)
    } return [0, 0, 0, 0] })()`
await b.go('', 3500); const usual = await b.run(colour)
const { identifier } = await b.send('Page.addScriptToEvaluateOnNewDocument', { source: 'const ask = requestAnimationFrame.bind(window); let n = 0; window.requestAnimationFrame = f => ask(t => f(++n > 2 && n < 7 ? t - 4000 * n : t))' })
await b.go('', 4500); const after = await b.run(colour); await b.send('Page.removeScriptToEvaluateOnNewDocument', { identifier })
check('a clock that jumps back does not spoil the scene', usual[3] > 5 && usual.every((v, i) => Math.abs(v - after[i]) < 6), { usual, after }); await b.go()
await b.run(`document.querySelector('nav a[href="#app"]').click()`)
// Both scroll there smoothly, and start late on a busy machine: up to 6 seconds to get there, and then it has to stay.
const arrives = async (code, at) => { let now; for (let i = 0; i < 20; i++) { await wait(300); now = await b.run(code); if (Math.abs(now - at) < 3) { await wait(500); return b.run(code) } } return now }
check('the page is in front', await b.run('document.visibilityState') === 'visible')
const stop = await arrives(`document.querySelector('#app').getBoundingClientRect().top`, 0), place = await b.run('scrollY')
check('a jump link arrives', Math.abs(stop) < 3, String(stop))
await b.go('docs/', 500); await b.run('history.back()'); const again = await arrives('scrollY', place)
check('going back finds the scene and the place', place > 5000 && Math.abs(again - place) < 3 && await b.run(`document.documentElement.classList.contains('ready')`) && await b.run(drawn), { place, again })
await jump(b, 2); await b.send('Emulation.setFocusEmulationEnabled', { enabled: true }); await b.send('Page.setWebLifecycleState', { state: 'frozen' }); await wait(400); await b.send('Page.setWebLifecycleState', { state: 'active' }); await jump(b, 4); await wait(2000)
check('it goes on after the tab was asleep', await b.run(night) === 1)
await b.run('scrollTo(0, 0)'); await b.run('document.body.tabIndex = -1, document.body.focus()'); const stops = []
for (let i = 0; i < 40; i++) {
    for (const type of ['keyDown', 'keyUp']) await b.send('Input.dispatchKeyEvent', { type, key: 'Tab', code: 'Tab', windowsVirtualKeyCode: 9 })
    await wait(30); const s = await b.run(`(() => { const e = document.activeElement; if (!e || e === document.body) return null; const c = getComputedStyle(e); return { text: (e.getAttribute('aria-label') || e.textContent).trim().slice(0, 24), ring: c.outlineStyle !== 'none' && parseFloat(c.outlineWidth) >= 2 } })()`)
    if (!s) break; stops.push(s)
}
const reach = await b.run(`[...document.querySelectorAll('a[href], button, pre[tabindex]')].filter(e => e.checkVisibility()).length`)
check('the keyboard reaches every link, with a ring round it', stops.length >= reach && stops.every(s => s.ring), { reached: stops.length, of: reach, without: stops.filter(s => !s.ring) })
await b.run('scrollTo(0, 0)'); await jump(b, 2); await wait(800); const before = b.log.length
await b.run(`document.querySelector('canvas').getContext('webgl2').getExtension('WEBGL_lose_context').loseContext()`); await wait(900)
check('a lost picture gives way to the still ones', await b.run(`document.documentElement.classList.contains('still') && document.querySelectorAll('.still-pic')[2].checkVisibility()`)); b.log.splice(before)
await b.send('Network.setBlockedURLs', { urls: ['*scene.js*'] }); await b.go(); check('still pictures when the 3D part does not load', await b.run(`document.documentElement.classList.contains('still')`)); b.log.length = before
await b.send('Network.setBlockedURLs', { urls: [] })
await b.send('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-reduced-motion', value: 'reduce' }] })
const STILL = `(async () => { for (const i of document.querySelectorAll('.still-pic img')) { i.loading = 'eager'; await i.decode() } return [...document.querySelectorAll('.still-pic img')].filter(i => i.checkVisibility() && i.naturalWidth).length })()`
await b.go(); check('less motion: seven still pictures', await b.run(STILL) === 7)
for (const [w, h] of [[360, 740], [768, 1024], [1440, 900]]) { await b.size(w, h); await wait(150); const o = await b.run(WIDE); check(`still version at ${w}`, o.by <= 0 && !o.who.length, o); await b.picture(`still-${w}`) }
const c = await b.run(CONTRAST); check('contrast of the still version', !c.poor.length, c)
await b.send('Emulation.setEmulatedMedia', { features: [] })
await b.send('Emulation.setScriptExecutionDisabled', { value: true }); await b.size(1440, 900); await b.go()
check('without JavaScript', await b.run(`getComputedStyle(document.querySelector('.view')).display === 'none' && document.querySelector('.still-pic').checkVisibility()`))
check('no errors in the console', !b.log.length, b.log); check('nothing is asked of other sites', !b.outside.length, b.outside)
await b.end()

const flat = await browser(['--disable-gpu', '--disable-3d-apis']); await flat.size(1440, 900); await flat.go()
check('without WebGL', await flat.run(`document.documentElement.classList.contains('still')`) && await flat.run(STILL) === 7); await flat.end()
server.close(); console.log(`${good} passed, ${bad} failed`); process.exit(bad ? 1 : 0)
