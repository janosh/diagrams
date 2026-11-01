import { render } from 'svelte/server'
import { execFileSync } from 'node:child_process'
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { expect, it, onTestFinished, vi } from 'vite-plus/test'
import { goto } from '$app/navigation'
import { url_with_params } from 'svelte-widgets/browser'
import { gallery_count_for } from '../src/lib/gallery.js'
import {
  cancel_search_write,
  filters,
  is_refinement,
  search_settle_ms,
  write_filter_url,
} from '../src/lib/state.svelte.js'
import euler_angles from '../../assets/euler-angles/euler-angles.yml'
import euler_angles_source from '../../assets/euler-angles/euler-angles.typ?raw'
import euler_angles_tex from '../../assets/euler-angles/euler-angles.tex?raw'
import Layout from '../src/routes/+layout.svelte'
import ErrorPage from '../src/routes/+error.svelte'
import { load } from '../src/routes/[slug]/+page.server.js'
import config from '../vite.config.js'

vi.mock(`#lib`, () => {
  const diagrams = [
    {
      slug: `euler-angles`,
      title: `Euler Angles`,
      source_types: [`typ`, `tex`],
      tags: [`physics`, `geometry`],
    },
    {
      slug: `euler-angles-alternative`,
      title: `Euler Angles`,
      tags: [`geometry`],
    },
    {
      slug: `which-band-gap-do-you-mean`,
      title: `Which Band Gap Do You Mean?`,
      creator: `Gödel`,
      source_types: [`typ`],
      tags: [`physics`, `electronics`],
    },
  ]
  return {
    diagrams,
    sorted_diagrams: diagrams,
    tags: [`electronics`, `geometry`, `physics`],
  }
})
vi.mock(`$app/navigation`, () => ({ goto: vi.fn(), afterNavigate: vi.fn() }))
vi.mock(`$app/state`, () => ({
  page: { status: 500, error: { message: `Unable to load diagram` } },
}))

it(`renders the gallery command menu with unique IDs even when titles repeat`, () => {
  expect(() => render(Layout)).not.toThrow()
})

it(`links server errors to the GitHub issue tracker`, () => {
  expect(render(ErrorPage).body).toContain(
    `href="https://github.com/janosh/diagrams/issues"`,
  )
})

it(`loads only the requested diagram and rejects unknown slugs`, async () => {
  const event = { params: { slug: `euler-angles` } } as Parameters<typeof load>[0]
  expect(await load(event)).toEqual({
    diagram: {
      slug: `euler-angles`,
      title: `Euler Angles`,
      source_types: [`typ`, `tex`],
      tags: [`physics`, `geometry`],
      sources: [
        { ext: `typ`, code: euler_angles_source },
        { ext: `tex`, code: euler_angles_tex },
      ],
    },
  })
  event.params.slug = `which-band-gap-do-you-mean`
  expect(await load(event)).toMatchObject({
    diagram: {
      slug: event.params.slug,
      sources: [
        {
          ext: `typ`,
          code: typst_sources[
            `../../assets/${event.params.slug}/${event.params.slug}.typ`
          ],
        },
      ],
    },
  })
  event.params.slug = `unknown`
  await expect(Promise.resolve().then(() => load(event))).rejects.toMatchObject({
    status: 404,
    body: { message: `Page 'unknown' not found` },
  })
})

it(`loads YAML metadata with string dates and rendered descriptions`, () => {
  expect(euler_angles.date).toBe(`2020-10-08`)
  expect(euler_angles.title).toBe(`Euler Angles`)
  expect(euler_angles.description).toMatch(/^<p>/u)
  expect(euler_angles.description).toContain(`<a href="../change-of-variables">`)
})

const typst_sources = import.meta.glob<string>(`../../assets/**/*.typ`, {
  eager: true,
  query: `?raw`,
  import: `default`,
})

const compound_sources = Object.entries(typst_sources).filter(
  ([, source]) => source.includes(`#let card_body(`) || source.includes(`#let card(`),
)

it.each([
  [``, ``, `all`, [], ``],
  [`search=&tag=&tag_mode=all`, ``, `all`, [], ``],
  [
    `search=Euler+%26+%CE%B1%2B&tag=physics,geometry&tag_mode=any`,
    `Euler & α+`,
    `any`,
    [`physics`, `geometry`],
    `&search=Euler+%26+%CE%B1%2B&tag=physics,geometry&tag_mode=any`,
  ],
  [
    `tag=physics,,physics,unknown&tag_mode=invalid`,
    ``,
    `all`,
    [`physics`, `unknown`],
    `&tag=physics,unknown`,
  ],
  [`tag_mode=any`, ``, `any`, [], `&tag_mode=any`],
] as const)(
  `restores and serializes gallery filters from %s`,
  (query, search, tag_mode, tags, encoded) => {
    filters.search = `stale search`
    filters.tag_mode = `any`
    filters.tags = [`stale tag`]
    filters.read_url(new URLSearchParams(query))
    expect({
      search: filters.search,
      tag_mode: filters.tag_mode,
      tags: filters.tags,
    }).toEqual({ search, tag_mode, tags })
    expect(
      url_with_params(
        filters.url_entries,
        new URL(`https://example.com/?keep=1#results`),
      ),
    ).toBe(`/?keep=1${encoded}#results`)
    for (const pathname of [`.`, `euler-angles`]) {
      expect(filters.url_for(pathname)).toBe(
        `${pathname}${encoded ? `?${encoded.slice(1)}` : ``}`,
      )
    }
  },
)

it.each([
  [`../euler-angles`, `/euler-angles?search=Euler&tag=physics,geometry&tag_mode=any`],
  [
    `/euler-angles?source=tex#code`,
    `/euler-angles?source=tex&search=Euler&tag=physics,geometry&tag_mode=any#code`,
  ],
  [
    `https://example.com/euler-angles?keep=1#code`,
    `/euler-angles?keep=1&search=Euler&tag=physics,geometry&tag_mode=any#code`,
  ],
  [`https://external.example/euler-angles`, `https://external.example/euler-angles`],
  [`mailto:author@example.com`, `mailto:author@example.com`],
  [`/license`, `/license`],
  [`#code`, `#code`],
] as const)(
  `preserves gallery context only on related diagram links: %s`,
  (href, expected) => {
    const current_url = new URL(
      `https://example.com/which-band-gap-do-you-mean?source=typ`,
    )
    filters.read_url(
      new URLSearchParams(`search=Euler&tag=physics,geometry&tag_mode=any`),
    )
    expect(filters.related_url(href, current_url)).toBe(expected)
    filters.read_url(new URLSearchParams())
    expect(filters.related_url(expected, current_url)).toBe(
      expected.replace(/[?&]search=Euler&tag=physics,geometry&tag_mode=any/u, ``),
    )
  },
)

it.each([
  [``, [1, 2, 2], 3],
  [`search=ＥＵＬＥＲ+angles`, [0, 2, 1], 2],
  [`search=godel`, [1, 0, 1], 1], // diacritic-insensitive
  [`tag=physics`, [1, 1, 2], 2],
  [`tag=physics,geometry`, [0, 1, 1], 1],
  [`tag=electronics`, [1, 0, 1], 1],
  [`tag=physics&tag_mode=any`, [2, 3, 2], 2],
  [`tag=physics,geometry&tag_mode=any`, [3, 2, 2], 3],
  [`search=Euler&tag=physics&tag_mode=any`, [1, 2, 1], 1],
  [`search=Euler&tag=electronics`, [0, 0, 0], 0],
  [`search=absent&tag=physics&tag_mode=any`, [0, 0, 0], 0],
  [`tag=unknown&tag_mode=any`, [1, 2, 2], 0],
] as const)(`previews contextual tag counts for %s`, (query, counts, result_count) => {
  filters.read_url(new URLSearchParams(query))
  expect(filters.filtered).toHaveLength(result_count)
  expect(filters.tag_counts).toEqual(
    new Map(
      [`electronics`, `geometry`, `physics`].map((label, idx) => [label, counts[idx]]),
    ),
  )
})

it(`keeps gallery sources standalone with only package imports`, () => {
  expect(compound_sources.length).toBeGreaterThan(0)
  for (const [path, source] of Object.entries(typst_sources)) {
    expect(source, path).toBe(readFileSync(new URL(path, import.meta.url), `utf-8`))
    expect(source, path).not.toMatch(/#(?:import|include)\s+["'](?!@)/u)
  }
})

it.each(compound_sources)(
  `compiles copied %s without repository files`,
  // The fractal atlas can exceed 25 seconds; allow a minute for each compilation.
  { timeout: 65_000 },
  (_path, source) => {
    const svg = execFileSync(
      `typst`,
      [`compile`, `--format`, `svg`, `--pages`, `1`, `-`, `-`],
      {
        input: source,
        cwd: tmpdir(),
        timeout: 60_000,
        maxBuffer: 32 * 1024 ** 2,
      },
    )
    expect(svg.toString()).toMatch(/^<svg\b/u)
  },
)

// A cold Typst package cache can exceed Vitest's default five-second limit in CI.
it(`renders coincident Euler axes without zero-length arcs`, { timeout: 30_000 }, () => {
  const source = euler_angles_source.replaceAll(
    /#let (?<angle>precession|nutation|rotation) = [^\n]+/gu,
    `#let $<angle> = 0deg`,
  )
  expect(source.match(/#let (?:precession|nutation|rotation) = 0deg/gu)).toHaveLength(3)
  execFileSync(`typst`, [`compile`, `-`, `-`], { input: source, timeout: 25_000 })
})

it(`keeps visible gallery entries complete and internal links resolvable after consolidation`, () => {
  const metadata = import.meta.glob<{ hide?: boolean; description?: string }>(
    `../../assets/**/*.yml`,
    { eager: true, import: `default` },
  )
  const files = new Set(Object.keys(import.meta.glob(`../../assets/**/*`)))
  const visible_entries = Object.entries(metadata).filter(([, data]) => !data.hide)
  const visible = new Set(visible_entries.map(([path]) => path.split(`/`).at(-2)))
  for (const [path, data] of visible_entries) {
    const base = path.slice(0, -4)
    for (const extension of [`.avif`, `.png`, `.pdf`]) {
      expect(files.has(`${base}${extension}`), `${path}: missing ${extension}`).toBe(true)
    }
    expect(files.has(`${base}-hd.png`), `${path}: obsolete HD suffix`).toBe(false)
    expect(files.has(`${base}-dark.png`), `${path}: obsolete dark PNG`).toBe(false)
    expect(files.has(`${base}.typ`) || files.has(`${base}.tex`), path).toBe(true)
    for (const match of (data.description ?? ``).matchAll(
      /href="(?:\.\.\/|https:\/\/(?:diagrams\.janosh\.dev|janosh\.github\.io\/diagrams)\/)(?<slug>[^/"#?]+)(?:["#?])/gu,
    )) {
      const slug = match.groups?.slug
      expect(visible.has(slug), `${path}: broken diagram link ${slug}`).toBe(true)
    }
  }
})

it.each([
  [`---\n\n**Visible**`, `<hr>\n<p><strong>Visible</strong></p>\n`],
  // svelte-widgets' strict Markdown has no setext headings, so `---` after text is a rule
  [
    `---\ntitle: Keep me\n---\nAfter`,
    `<hr>\n<p>title: Keep me</p>\n<hr>\n<p>After</p>\n`,
  ],
  [`  `, null],
])(`renders YAML description %j without frontmatter`, async (description, expected) => {
  const plugin = config.plugins.find((candidate) => `transform` in candidate)
  if (!plugin || !(`transform` in plugin) || typeof plugin.transform !== `function`)
    throw new Error(`Missing YAML transform`)
  // a bare PNG signature + IHDR header with known dimensions stands in for the artwork
  const dir = mkdtempSync(`${tmpdir()}/yaml-`)
  onTestFinished(() => rmSync(dir, { recursive: true }))
  const header = Buffer.from(`89504e470d0a1a0a0000000d49484452`, `hex`)
  const size = Buffer.alloc(8)
  size.writeUInt32BE(321, 0)
  size.writeUInt32BE(123, 4)
  writeFileSync(`${dir}/example.png`, Buffer.concat([header, size]))
  const result = await plugin.transform(
    JSON.stringify({ title: `Example`, description }),
    `${dir}/example.yml`,
  )
  if (!result) throw new Error(`Expected YAML module`)
  const { default: data } = await import(
    /* @vite-ignore */ `data:text/javascript,${encodeURIComponent(result.code)}`
  )
  expect(data).toEqual({
    title: `Example`,
    description: expected,
    image_width: 321,
    image_height: 123,
  })
})

it.each([
  [1, 160, 24],
  [24, 160, 24],
  [25, 160, 48],
  [145, 160, 160],
  [24, 1, 1],
  [24, 0, 0],
])(
  `shows enough cards for a request of %i out of %i`,
  (required_count, total_count, expected_count) =>
    expect(gallery_count_for(required_count, total_count)).toBe(expected_count),
)

it.each([
  [`a first search adds an entry`, ``, [`t`, `torus`], [false]],
  [`refining a search updates its entry`, `torus`, [`torus p`, `torus plane`], [true]],
  [`an unrelated search adds an entry`, `magnet`, [`g`, `graph`], [false]],
  [`clearing the search adds an entry`, `torus`, [`toru`, ``], [false]],
  [`a settled search writes nothing`, `torus`, [`toru`, `torus`], []],
] as const)(`search history: %s`, (_, committed, edits, expected_replace) => {
  vi.useFakeTimers()
  onTestFinished(() => {
    vi.useRealTimers()
  })
  vi.mocked(goto).mockClear()
  const page = { url: new URL(`https://example.test/?search=${committed}`) }
  filters.read_url(page.url.searchParams)
  for (const search of edits) {
    filters.search = search
    write_filter_url(page)
    vi.advanceTimersByTime(search_settle_ms - 1) // keystrokes faster than the settle time
  }
  expect(goto).not.toHaveBeenCalled()
  vi.advanceTimersByTime(1)
  const calls = vi.mocked(goto).mock.calls
  expect(calls.map(([, options]) => options?.replace)).toEqual(expected_replace)
})

it(`writes tag changes at once and drops a pending search write on navigation`, () => {
  vi.useFakeTimers()
  onTestFinished(() => {
    vi.useRealTimers()
  })
  vi.mocked(goto).mockClear()
  const page = { url: new URL(`https://example.test/?search=torus`) }
  filters.read_url(page.url.searchParams)
  filters.tags = [`physics`]
  write_filter_url(page)
  expect(vi.mocked(goto).mock.calls).toEqual([
    [`/?search=torus&tag=physics`, { replace: true, reset: false }],
  ])
  filters.search = `magnet`
  write_filter_url(page)
  cancel_search_write()
  vi.runAllTimers()
  expect(goto).toHaveBeenCalledTimes(1)
  filters.read_url(new URLSearchParams())
})

it.each([
  [``, ``, true],
  [``, `a`, false],
  [`torus`, `TORUS  plane`, true],
  [`torus plane`, `plane`, true],
  [`torus`, `tours`, false],
])(`is_refinement(%j, %j) is %s`, (before, after, expected) => {
  expect(is_refinement(before, after)).toBe(expected)
})
