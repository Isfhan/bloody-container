// The whole command as you type it, Docker and bctl in turns. Usage: node commands.mjs docker bctl     Both need the image bloody-bench:1 (see the README).
import { spawnSync } from 'node:child_process'
const [docker, bctl] = process.argv.slice(2), out = {}
const middle = r => { r.sort((a, b) => a - b); return `${r[r.length >> 1].toFixed(0)} ms (${r[0].toFixed(0)} to ${r.at(-1).toFixed(0)})` }
for (const net of ['none', 'bridge']) for (let i = 0; i < 8; i++) for (const [name, program] of [['docker', docker], ['bctl', bctl]]) {
    const t = performance.now(), r = spawnSync(program, ['run', '--rm', '--net', net, 'bloody-bench:1', 'true'])
    if (r.status !== 0) throw Error(name + ': ' + r.stderr)
    if (i) (out[name + ' ' + net] ??= []).push(performance.now() - t) // the first is for warming up
}
for (const k in out) console.log(k, middle(out[k]))
