<script module lang="ts">
  import grammar_typst from '@wooorm/starry-night/source.typst'
  import grammar_latex from '@wooorm/starry-night/text.tex.latex'
  import { create_highlighter } from 'svelte-widgets/highlight'

  // shared across detail pages; grammars load on the first highlight
  const { highlight } = create_highlighter([grammar_latex, grammar_typst])
</script>

<script lang="ts">
  import { afterNavigate } from '$app/navigation'
  import { page } from '$app/state'
  import { sorted_diagrams, source_langs, type SourceExt } from '#lib'
  import DiagramCard from '#lib/DiagramCard.svelte'
  import { filters, preserve_filter_links, replace_url } from '#lib/state.svelte.js'
  import Tags from '#lib/Tags.svelte'
  import { homepage, repository } from '#package.json'
  import { CodeBlock, FullscreenButton, Icon, PrevNext, Tabs } from 'svelte-widgets'
  import {
    Code,
    Download,
    FilePDF,
    FilePNG,
    FileXML,
    GitHub,
    HomeOutline,
    Overleaf,
  } from 'svelte-widgets/icons'
  import { strip_html } from 'svelte-widgets/utils'
  import { sync_url_params } from 'svelte-widgets/browser'

  let { data } = $props()
  let {
    title,
    description,
    sources,
    image,
    image_width,
    image_height,
    tags,
    slug,
    creator,
    creator_url,
    url,
    downloads,
  } = $derived(data.diagram)
  const download_options = {
    '.png': { icon: FilePNG, label: `PNG` },
    '.pdf': { icon: FilePDF, label: `PDF` },
    '.svg': { icon: FileXML, label: `SVG` },
  }
  // production serves downloads from GitHub so we don't re-upload assets with every build
  let asset_path = $derived(`assets/${slug}/${slug}`)
  let base_uri = $derived(`${repository}/raw/refs/heads/main/${asset_path}`)
  let plain_description = $derived(description && strip_html(description))

  // prev/next walks the active home-page filter; fall back to all diagrams when the current
  // one isn't in the filtered set (direct navigation, or the filter excludes it)
  let nav_diagrams = $derived(
    filters.filtered.some((diagram) => diagram.slug === slug)
      ? filters.filtered
      : sorted_diagrams,
  )

  const default_source = $derived(sources[0]?.ext)
  let code_tab = $derived<SourceExt | undefined>(default_source)
  // Restore only after hydration, then follow query changes and reused detail routes.
  afterNavigate(() => {
    const source = page.url.searchParams.get(`source`)
    code_tab = sources.find(({ ext }) => ext === source)?.ext ?? default_source
  })
  const change_source = (source: SourceExt) =>
    sync_url_params(
      [...filters.url_entries, [`source`, source, default_source]],
      page.url,
      (next_url) => replace_url(page.url.hash ? next_url : `${next_url}#code`),
    )
  let diagram_wrapper = $state<HTMLDivElement>()
  let selected_source = $derived(
    sources.find(({ ext }) => ext === code_tab) ?? sources[0],
  )
</script>

<svelte:head>
  <title>{title} | Scientific Diagrams</title>
  <meta property="og:title" content="{title} | Scientific Diagrams" />
  {#if plain_description}
    <meta name="description" content={plain_description} />
    <meta property="og:description" content={plain_description} />
  {/if}
  <meta property="og:image" content="{base_uri}.png" />
  <meta property="og:image:alt" content={title} />
  <meta property="og:url" content="{homepage}/{slug}" />
  <meta name="twitter:card" content="summary" />
</svelte:head>

<a
  href={filters.url_for(`.`)}
  class="large-link home-link"
  data-sveltekit-preload-code="eager">
  <Icon icon={HomeOutline} /> home
</a>
<h1>{title}</h1>

{#if creator || url}
  <p>
    {#if creator}
      Creator: {#if creator_url}
        <a href={creator_url}>{creator}</a>
      {:else}
        {creator}
      {/if}
    {/if}
    {#if url}
      (<a href={url}>original</a>)
    {/if}
  </p>
{/if}

<section class="description">
  <Tags {tags} style="--tags-cursor: default" />

  {#if description}
    {#key description}
      <div {@attach preserve_filter_links}>{@html description}</div>
    {/key}
    <br />
  {/if}
</section>

<!-- svelte-ignore a11y_no_noninteractive_tabindex (Fullscreen overflow needs explicit focus for keyboard scrolling) -->
<div
  class="diagram-wrapper"
  bind:this={diagram_wrapper}
  role="region"
  aria-label="{title} diagram"
  tabindex="0">
  {#key slug}
    <img
      src={image}
      width={image_width}
      height={image_height}
      alt={title}
      class="diagram"
      data-preserve-colors={data.diagram.preserve_colors || undefined} />
  {/key}
  <FullscreenButton
    wrapper={diagram_wrapper}
    placement="corner"
    style="border: 0; font-size: 18pt; transition: color 0.2s" />
</div>

<h2>
  <Icon icon={Download} /> Download
</h2>
<section>
  {#each downloads as ext (ext)}
    {const { icon, label } = $derived(download_options[ext])}
    <a href="{base_uri}{ext}" target="_blank" rel="noreferrer" class="large-link">
      <Icon {icon} />
      {label}
    </a>
  {/each}
</section>

<h2 id="code">
  <Icon icon={Code} /> Code
</h2>
{#snippet source_block()}
  {#if selected_source}
    {const { ext, code } = $derived(selected_source)}
    <div class="source">
      <CodeBlock
        {code}
        language={ext}
        {highlight}
        title="{slug}.{ext}"
        icon={source_langs[ext].icon}
        line_count
        copy>
        {#snippet actions()}
          <a
            href="{repository}/blob/main/{asset_path}.{ext}"
            target="_blank"
            rel="noreferrer"
            aria-label="View source on GitHub">
            <Icon icon={GitHub} />
          </a>
          <!-- https://github.com/typst/webapp-issues/issues/516 tracks a Typst web app API for opening code files -->
          {#if ext === `tex`}
            <a
              href={`https://www.overleaf.com/docs?snip_uri=${base_uri}.tex`}
              target="_blank"
              rel="noreferrer"
              aria-label="Open in Overleaf">
              <Icon icon={Overleaf} />
            </a>
          {/if}
        {/snippet}
      </CodeBlock>
    </div>
  {/if}
{/snippet}
{#if sources.length > 1}
  <Tabs
    items={sources.map(({ ext }) => ({ value: ext }))}
    bind:value={code_tab}
    on_change={change_source}
    label="Code language"
    class="code-tabs">
    {#snippet tab({ item })}
      {const { icon, lang } = $derived(source_langs[item.value])}
      <Icon {icon} />{lang}
    {/snippet}
    {#snippet panel({ selected })}
      {#if selected}{@render source_block()}{/if}
    {/snippet}
  </Tabs>
{:else}
  {@render source_block()}
{/if}

<PrevNext
  items={nav_diagrams.map((diagram) => ({
    href: diagram.slug,
    label: diagram.title,
    diagram,
  }))}
  current={slug}
  style="max-width: var(--content-max-width); margin: auto">
  {#snippet children({ item: { href, diagram }, kind })}
    <div style="text-align: center">
      <h3>
        <a href={filters.url_for(href)}>
          {@html kind == `next` ? `Next &rarr;` : `&larr; Previous`}
        </a>
      </h3>
      <DiagramCard item={diagram} navigation style="max-width: 280px; font-size: 10pt" />
    </div>
  {/snippet}
</PrevNext>

<style>
  h1 {
    font-size: 2em;
  }
  :where(h1, h2) {
    border-bottom: 2px solid var(--link-hover);
    max-width: 12em;
    margin: 1em auto;
    padding-bottom: 8pt;
    text-align: center;
  }
  h2 {
    display: flex;
    justify-content: center;
    align-items: center;
    gap: 0.35em;
  }
  p {
    text-align: center;
  }
  section {
    max-width: var(--content-max-width);
    margin: 1em auto;
    line-height: 3ex;
    text-align: center;
  }
  section.description {
    text-align: left;
  }
  .diagram-wrapper {
    position: relative;
    width: fit-content;
    max-width: min(850px, 90vw);
    margin: 2em auto;
    --fullscreen-btn-bg: transparent;
    --fullscreen-btn-hover-bg: transparent;
    --fullscreen-btn-color: var(--text-secondary);
    --fullscreen-btn-padding: 4pt;
    &:focus-visible {
      outline: 2px solid var(--link-color);
      outline-offset: -2px;
    }
  }
  :global(.diagram-wrapper .fullscreen-btn:hover) {
    color: var(--link-hover);
  }
  .diagram {
    padding: 1em;
    box-sizing: border-box;
    max-width: 100%;
    height: auto;
    object-fit: scale-down;
    border-radius: 1ex;
    display: block;
  }
  .diagram-wrapper:fullscreen {
    background-color: var(--page-bg);
    display: grid;
    width: 100%;
    max-width: none;
    height: 100%;
    margin: 0;
    place-items: center;
    overflow: auto;
    --fullscreen-btn-position: fixed;
  }
  .diagram-wrapper:fullscreen .diagram {
    max-height: 100%;
  }
  a.large-link {
    display: inline-flex;
    align-items: center;
    gap: 0.25em;
    background: var(--nav-bg);
    padding: 0 7pt;
    border-radius: 4pt;
    margin: 2pt;
    transition:
      color 0.3s,
      background-color 0.3s;
    font-size: 16pt;
  }
  a.large-link:hover {
    background: var(--card-bg);
  }
  .source {
    max-width: var(--content-max-width);
    margin: 3em auto;
    --code-block-bg: var(--pre-bg);
    --code-block-radius: 3pt;
    --code-block-padding: 1em;
    --code-block-header-padding: 0.75em 1em 0;
    :is(a, :global([data-sms-copy])) {
      display: inline-flex;
      border: none;
      padding: 3pt 1ex;
      border-radius: 3pt;
      background: var(--button-bg);
      font: inherit;
      cursor: pointer;
    }
  }
  .home-link {
    position: absolute;
    top: 2em;
    left: 2em;
  }
  :global(.code-tabs .tabs-list) {
    display: flex;
    max-width: fit-content;
    margin: -0.5em auto 0;
    padding: 2pt;
    border-radius: 5pt;
    background: var(--nav-bg);
    border: 1px solid var(--border);
  }
  :global(.code-tabs .tabs-tab) {
    display: inline-flex;
    place-items: center;
    gap: 2pt;
    padding: 2pt 9pt;
    border: none;
    border-radius: 3pt;
    background: transparent;
    color: var(--text-secondary);
    font-size: 10pt;
    line-height: 1.2;
    cursor: pointer;
    transition:
      color 0.2s,
      background-color 0.2s;
  }
  :global(.code-tabs .tabs-tab:hover) {
    color: var(--text-color);
  }
  :global(.code-tabs .tabs-tab:focus-visible) {
    outline: 2px solid var(--link-color);
    outline-offset: 2px;
  }
  :global(.code-tabs .tabs-tab[data-state='active']) {
    color: var(--text-color);
    background: var(--button-bg);
  }
</style>
