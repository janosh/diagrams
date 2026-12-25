import adapter from '@sveltejs/adapter-static'
import { enhancedImages } from '@sveltejs/enhanced-img'
import { sveltekit } from '@sveltejs/kit/vite'
import { assert_ok, create_markdown } from 'svelte-widgets/markdown'
import { readFileSync } from 'node:fs'
import { make_config } from 'svelte-widgets/vite-config'
import { yaml_plugin } from 'svelte-widgets/yaml'
import type { YamlMetadata } from './src/lib/index.js'

const engine = create_markdown({ math: { throwOnError: false }, frontmatter: false })

export default {
  // shared lint/fmt/build/staged
  ...make_config({
    // dead branches, reliable only with tsconfig's noUncheckedIndexedAccess
    lint: { rules: { 'typescript/no-unnecessary-condition': `error` } },
  }),
  plugins: [
    enhancedImages(),
    sveltekit({ adapter: adapter() }),
    yaml_plugin({
      // Render within the YAML import so source Markdown and its parser stay out of
      // the client bundle. Vite watches the imported file for metadata and prose edits.
      async transform(data, filename) {
        const metadata = data as YamlMetadata
        // PNG stores intrinsic dimensions in its IHDR header (before pixel data).
        // The AVIF is encoded at exactly the same dimensions as this lossless master.
        if (!metadata.hide) {
          const png_path = filename.replace(/\.yml$/u, `.png`)
          const png = readFileSync(png_path)
          if (png.toString(`latin1`, 12, 16) !== `IHDR`)
            throw new Error(`Invalid PNG header: ${png_path}`)
          metadata.image_width = png.readUInt32BE(16)
          metadata.image_height = png.readUInt32BE(20)
        }
        const { description } = metadata
        return {
          ...metadata,
          description: description?.trim()
            ? assert_ok(await engine.render(description, { filename }))
            : null,
        }
      },
    }),
  ],
  server: {
    fs: {
      allow: [`..`], // needed to import ../assets
    },
    port: 3000,
  },
  preview: { port: 3000 },
}
