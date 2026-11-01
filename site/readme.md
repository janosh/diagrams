<p align="center">
  <img src="../assets/favicon.svg" alt="Scientific Diagrams" height=150>
</p>

# Scientific Diagram Collection

Source code for gallery of CeTZ (Typst) and TikZ (LaTeX) diagrams. Built with [SvelteKit](https://kit.svelte.dev).

## Running this site locally

1. Clone this repo and install dependencies:

   ```sh
   git clone https://github.com/janosh/diagrams
   cd diagrams/site
   pnpm install
   ```

2. Start the dev server:

   ```sh
   pnpm exec vp dev
   ```

Navigate to `http://localhost:3000`. You should see a development server with this site running. Edit a component file in `src/`, save it and the page will hot-reload to display your changes.

## Build for production

To build and serve an optimized version of the app, run

```sh
pnpm exec vp build && pnpm exec vp preview
```
