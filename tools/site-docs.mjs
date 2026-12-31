// Writes site/docs/ from the Markdown files, so that the page and the repository say the same.
// Usage, in the repository: node tools/site-docs.mjs   (needs GitHub's command line, `gh`, which turns Markdown into HTML)
import fs from 'node:fs'; import path from 'node:path'; import { execFileSync } from 'node:child_process'
const read = f => fs.readFileSync(f, 'utf8').replaceAll('\r', ''), repo = 'https://github.com/Isfhan/bloody-container/blob/main/'
const part = (t, from, to) => t.slice(t.indexOf('\n' + from) + 1, t.indexOf('\n' + to) + 1)
const readme = read('README.md')
const pages = [
  ['index', 'Get started', '', '# Get started\n\nInstall Bloody Container, run your first container, and find the commands you know.\n\n' + part(readme, '## Install', '## Size and memory')],
  ['commands', 'Commands', 'docs/docker-commands.md'],
  ['troubleshooting', 'If something goes wrong', 'docs/troubleshooting.md'],
  ['desktop', 'The desktop app', 'docs/desktop.md'],
  ['agents', 'For AI assistants', 'docs/agents.md'],
  ['how-it-works', 'How it works', 'docs/how-it-works.md'],
  ['what-works', 'What works, and what is missing', '', '# What works, and what is missing\n\n' + part(readme, '## What works', '## Help out') + '\n' + part(readme, '## Size and memory', '## What works')],
  ['roadmap', 'Roadmap', 'ROADMAP.md'], ['changelog', 'Changelog', 'CHANGELOG.md'],
  ['contributing', 'Help out', 'CONTRIBUTING.md'], ['security', 'Security', 'SECURITY.md'],
].map(([name, title, file, text]) => ({ name, title, file: file || 'README.md', text: text ?? read(file) }))
const plain = h => h.replace(/<[^>]*>/g, '').trim()
const slug = h => plain(h).replace(/&[a-z]+;|&#\d+;/g, '').toLowerCase().replace(/[^\p{L}\p{N}\- _]/gu, '').replaceAll(' ', '-')
for (const p of pages) {
  p.html = execFileSync('gh', ['api', 'markdown', '--input', '-'], { input: JSON.stringify({ text: p.text, mode: 'markdown' }), encoding: 'utf8' })
    .replace(/<div class="markdown-heading"[^>]*>|<a id="user-content[^>]*>.*?<\/a>(<\/div>)?/gs, '')
    .replace(/<(h[1-6])[^>]*>(.*?)<\/\1>(\s*<\/div>)?/gs, (_, h, t) => `<${h} id="${slug(t)}">${t}</${h}>`)
    .replace(/<table[^>]*>/g, '<div class="scroll" tabindex="0" role="region" aria-label="Table"><table>').replaceAll('</table>', '</table></div>')
    .replace(/ (class|dir|rel|target)="[^"]*"/g, (m, a) => a === 'class' && !/ class="(scroll|pl-)/.test(m) ? '' : a === 'class' ? m : '')
  p.ids = new Set([...p.html.matchAll(/ id="([^"]*)"/g)].map(m => m[1]))
}
const used = new Set()
const where = (from, link) => {
  if (/^(https?:|mailto:)/.test(link)) return link
  const [file, hash = ''] = link.split('#'), full = file ? path.posix.normalize(path.posix.join(path.posix.dirname(from.file), file)) : from.file
  if (/^docs\/images\//.test(full)) { used.add(full); return full.slice(5) }
  const same = pages.filter(p => p.file === full), to = same.find(p => hash && p.ids.has(hash)) ?? (hash && same.length ? null : same[0])
  if (!to) return repo + full + (hash && '#' + hash)
  return to === from && hash ? '#' + hash : (to.name === 'index' ? './' : to.name + '.html') + (hash && '#' + hash)
}
fs.rmSync('site/docs', { recursive: true, force: true }); fs.mkdirSync('site/docs/images', { recursive: true })
for (const p of pages) {
  // GitHub wraps each picture in a link to itself; the picture is enough.
  const body = p.html.replace(/<a [^>]*href="[^"]*"[^>]*>(<img[^>]*>)<\/a>/g, '$1').replace(/ style="[^"]*"/g, '')
    .replace(/ (href|src)="([^"]*)"/g, (_, a, l) => ` ${a}="${where(p, l)}"`).replaceAll('<img ', '<img loading="lazy" ')
  const heads = [...body.matchAll(/<h2 id="([^"]*)">(.*?)<\/h2>/gs)].map(m => `<li><a href="#${m[1]}">${plain(m[2])}</a></li>`).join('')
  const nav = pages.map(q => `<li><a href="${q.name === 'index' ? './' : q.name + '.html'}"${q === p ? ' aria-current="page"' : ''}>${q.title}</a>${q === p && heads ? `<ul>${heads}</ul>` : ''}</li>`).join('\n      ')
  fs.writeFileSync(`site/docs/${p.name}.html`, `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${p.title}, Bloody Container</title>
<link rel="icon" href="../img/logo.svg" type="image/svg+xml">
<link rel="stylesheet" href="../style.css">
<link rel="stylesheet" href="../docs.css">
</head>
<body class="docs">
<a class="skip" href="#main">Skip to the text</a>
<header>
  <a class="home" href="../"><img src="../img/logo.svg" width="44" height="44" alt="">Bloody Container</a>
  <nav aria-label="Site"><a href="https://github.com/Isfhan/bloody-container">Source code</a></nav>
</header>
<div class="cols">
  <details class="toc" open><summary>Documentation</summary>
    <nav aria-label="Documentation"><ul>
      ${nav}
    </ul></nav>
  </details>
  <main id="main">
${body}
<p class="edit"><a href="${repo + p.file}">See this text on GitHub</a></p>
  </main>
</div>
<script>if (innerWidth < 900) document.querySelector('.toc').open = false</script>
</body>
</html>
`)
}
for (const f of used) fs.copyFileSync(f, 'site/' + f)
let bad = 0
for (const p of pages) for (const [, l] of fs.readFileSync(`site/docs/${p.name}.html`, 'utf8').matchAll(/ (?:href|src)="([^"]*)"/g)) {
  if (/^https?:/.test(l)) continue
  const [f, h] = l.split('#'), at = path.join('site/docs', f || p.name + '.html'), file = fs.existsSync(at) && fs.statSync(at).isDirectory() ? path.join(at, 'index.html') : at
  if (!fs.existsSync(file) || (h && !fs.readFileSync(file, 'utf8').includes(` id="${h}"`))) { bad++; console.log('broken link:', p.name, l) }
}
console.log(`${pages.length} pages, ${used.size} pictures, ${bad} broken links`); process.exitCode = bad ? 1 : 0

// Each page asks for its files by what is in them, so that a browser never mixes a new page with old files that it kept.
import crypto from 'node:crypto'
const stamp = f => crypto.createHash('sha256').update(/\.(js|css|svg)$/.test(f) ? read(f) : fs.readFileSync(f)).digest('hex').slice(0, 8)
const main = 'site/main.js'; fs.writeFileSync(main, read(main).replace(/scene\.js(\?v=\w+)?'/, () => `scene.js?v=${stamp('site/scene.js')}'`))
for (const f of ['site/index.html', 'site/licences.html', ...fs.readdirSync('site/docs').filter(n => n.endsWith('.html')).map(n => 'site/docs/' + n)])
  fs.writeFileSync(f, read(f).replace(/ (href|src)="([^":?#]+\.(?:css|js|webp|png|svg))(\?v=\w+)?"/g, (all, a, l) => { const at = path.join(path.dirname(f), l); return fs.existsSync(at) ? ` ${a}="${l}?v=${stamp(at)}"` : all }))
