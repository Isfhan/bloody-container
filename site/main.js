// Turns the still page into the moving one, if the browser can and the person has not asked for less motion.
const root = document.documentElement, still = () => { root.classList.remove('live'); root.classList.add('still') }
const calm = matchMedia('(prefers-reduced-motion: reduce)')
const canvas = document.querySelector('canvas')

// Asked on a spare canvas first, so that nobody downloads a 3D library that cannot run.
function can3d() {
    const gl = document.createElement('canvas').getContext('webgl2')
    gl?.getExtension('WEBGL_lose_context')?.loseContext()
    return !!gl
}

if (!root.classList.contains('live') || !can3d()) still()
else import('./scene.js?v=c3ad6775').then(scene => {
    const tags = [...document.querySelectorAll('.tag')].map(el => [el.dataset.at, el, +el.dataset.from, +el.dataset.to])
    scene.start(canvas, document.querySelector('.story'), [...document.querySelectorAll('.beat')], tags)
    root.classList.add('ready')
}).catch(still)
canvas.addEventListener('webglcontextlost', still)
calm.addEventListener('change', () => location.reload())

for (const b of document.querySelectorAll('[data-copy]')) {
    b.hidden = !navigator.clipboard
    b.addEventListener('click', async () => {
        await navigator.clipboard.writeText(document.getElementById(b.dataset.copy).textContent.trim())
        b.textContent = 'Copied'; setTimeout(() => { b.textContent = 'Copy' }, 1600)
    })
}

// The window of the app shows one screen at a time. Without this script they stand below each other.
const picks = document.querySelector('.picks'), tour = picks.closest('.tour')
picks.hidden = false; tour.classList.add('chosen')
for (const b of picks.children) b.addEventListener('click', () => {
    for (const o of picks.children) o.setAttribute('aria-pressed', o === b)
    for (const f of tour.querySelectorAll('figure')) f.classList.toggle('on', f.dataset.shot === b.dataset.shot)
})
