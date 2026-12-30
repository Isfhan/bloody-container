# The landing page

Plain files, no build step. To look at it, serve this folder and open it in a browser (opening `index.html` as a file does not
run the 3D part):

```sh
python3 -m http.server 8137 --bind 127.0.0.1 --directory site
```

- `scene.js` is the 3D scene, `main.js` decides whether it runs. Without JavaScript or WebGL 2, or when less motion is asked for,
  the pictures `img/still-*.webp` take its place. They are captures of the same scene: take them again when it changes.
- `.github/workflows/pages.yml` publishes the folder, once GitHub Pages is switched on for the repository.
- Everything is served from here: no other site is contacted.

## What is not ours

| File | From (npm) | SHA-256 |
|---|---|---|
| `vendor/three-0.188.0.min.js` | `three` 0.188.0, MIT | `82a0146b14e6b258740197dc82e68026502f3f5c39330efdebf5fb9b939e8406` |
| `fonts/anybody.woff2` | `@fontsource-variable/anybody` 6.0.2, OFL 1.1 | `490f808f6f2e0215f43e44fc5b756769b8557dc4639ad85afc0844ed4b8656c5` |
| `fonts/hanken-grotesk.woff2` | `@fontsource-variable/hanken-grotesk` 6.0.2, OFL 1.1 | `d13336905b9d4300fcc457ec86a8d1ae52b64ee16fa9e208c6e81e061af51c85` |
| `fonts/spline-sans-mono.woff2` | `@fontsource/spline-sans-mono` 6.0.2, OFL 1.1 | `e23f3a645141f9b0f5d27cf64b8dbae3ff12ef2b39032f8e69807c55cba92771` |

three.js ships no minified file, so ours holds the parts that `vendor/three-entry.js` names, from the package whose npm integrity is
`sha512-GaivmqgAanchd5Jcw3qV2BY6HwWjkJsYDIuG7MHFNAiVFqrJJjgUtZR+wfCNNIfoWb7pFGcI5nywzfeyvCamYg==`:

```sh
npm install three@0.188.0 esbuild@0.25.0
npx esbuild vendor/three-entry.js --bundle --minify --format=esm --legal-comments=inline --outfile=vendor/three-0.188.0.min.js
```
