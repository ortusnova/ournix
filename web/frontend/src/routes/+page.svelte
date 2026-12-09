<script lang="ts">
  import { onMount } from 'svelte';
  import type { BlueprintResponse, Catalog } from '$lib/types';

  let catalog = $state<Catalog | null>(null);
  let blueprints = $state<BlueprintResponse[]>([]);
  let error = $state<string | null>(null);

  onMount(async () => {
    try {
      const [catRes, bpRes] = await Promise.all([
        fetch('/api/catalog'),
        fetch('/api/blueprints?limit=6')
      ]);
      if (catRes.ok) catalog = await catRes.json();
      if (bpRes.ok) blueprints = await bpRes.json();
    } catch (e) {
      error = String(e);
    }
  });
</script>

<section class="hero card">
  <span class="badge badge-homelab-cache">Multi-Axis NixOS Distro Builder</span>
  <h1>Tailor your system. Share your Desktop Art. Boot anywhere.</h1>
  <p class="subtitle">
    Ournix separates hardware quirks, GPU compute stacks, server/workstation profiles, and
    community Desktop Art into clean, composable NixOS axes. Compose a Blueprint here, get a
    6-character install code, and boot one Generic ISO that auto-detects your hardware and streams
    exact binaries from the cache.
  </p>
  <div class="cta-row">
    <a class="btn btn-primary" href="/compose">Open Multi-Axis Composer</a>
    <a class="btn" href="/art">Browse Desktop Art</a>
    <a class="btn" href="/hardware">Hardware Quirks DB</a>
    <a class="btn" href="/download">Download Generic ISO</a>
  </div>
</section>

{#if error}
  <p style="color: var(--red)">Failed to reach API: {error}</p>
{/if}

{#if catalog}
  <section class="section">
    <h2>Catalog Snapshot</h2>
    <div class="grid grid-3">
      <div class="card">
        <h3>{catalog.profiles.length} Use-Case Profiles</h3>
        <p class="muted">Workstations, headless servers, and LLM inference nodes.</p>
      </div>
      <div class="card">
        <h3>{catalog.quirks.length} Hardware Quirks</h3>
        <p class="muted">PCI/USB/DMI-matched fixes exportable to any NixOS flake.</p>
      </div>
      <div class="card">
        <h3>{catalog.art.length + (catalog.communityArt?.length ?? 0)} Composable Art Looks</h3>
        <p class="muted">
          {catalog.wms.length} WMs &times; {catalog.shells.length} Shells &times;
          {catalog.themes.length + (catalog.communityThemes?.length ?? 0)} Visual Themes, decoupled from hardware.
        </p>
      </div>
    </div>
  </section>

  <section class="section">
    <div class="section-head">
      <h2>Featured Desktop Art</h2>
      <a href="/art">View all &rarr;</a>
    </div>
    <div class="grid grid-3">
      {#each [...catalog.art, ...(catalog.communityArt ?? [])].slice(0, 3) as art}
        <div class="card">
          {#if art.preview.screenshots?.[0]}
            <a href="/art" class="home-shot-link">
              <img src={art.preview.screenshots[0]} alt="{art.name} preview" class="home-shot-img" />
            </a>
          {/if}
          <div class="row-between">
            <strong>{art.name}</strong>
            <span class="badge badge-{art.cachePolicy}">{art.cachePolicy}</span>
          </div>
          <div class="muted small" style="margin-top: 0.25rem;">
            {art.wm ?? art.desktop}{art.shell ? ` + ${art.shell}` : ''}{art.theme ? ` + ${art.theme}` : ''}
          </div>
          <p class="muted small">{art.description}</p>
          <div class="swatches" style="margin: 0.65rem 0;">
            {#each art.preview.palette as color}
              <span class="swatch" style="background: {color}" title={color}></span>
            {/each}
          </div>
          <a class="btn" href="/compose?art={art.id}">Use in Composer</a>
        </div>
      {/each}
    </div>
  </section>
{/if}

<section class="section">
  <div class="section-head">
    <h2>Recent Shared Blueprints</h2>
    <a href="/compose">Create Blueprint &rarr;</a>
  </div>
  {#if blueprints.length === 0}
    <div class="card muted">
      No blueprints published yet — create the first one in the <a href="/compose">Composer</a>.
    </div>
  {:else}
    <div class="grid grid-3">
      {#each blueprints as bp}
        <a class="card bp-card" href="/b/{bp.shortCode}">
          <div class="row-between">
            <strong>{bp.name}</strong>
            <code class="code-pill">{bp.shortCode}</code>
          </div>
          <p class="muted small">{bp.description || 'Custom Ournix configuration'}</p>
          <div class="meta-row">
            <span class="badge">{bp.spec.profile}</span>
            <span class="badge badge-{bp.validation.cachePolicy}">{bp.validation.cachePolicy}</span>
          </div>
        </a>
      {/each}
    </div>
  {/if}
</section>

<style>
  .hero {
    padding: 2rem;
    margin-bottom: 1.75rem;
    background: radial-gradient(circle at top right, rgba(56, 189, 248, 0.12), transparent 55%), var(--bg-card);
  }
  .hero h1 {
    margin: 0.75rem 0 0.6rem;
    font-size: 2rem;
    line-height: 1.2;
  }
  .subtitle {
    color: var(--muted);
    max-width: 780px;
    margin-bottom: 1.25rem;
  }
  .cta-row {
    display: flex;
    gap: 0.75rem;
    flex-wrap: wrap;
  }
  .section {
    margin-top: 2rem;
  }
  .section-head {
    display: flex;
    align-items: center;
    justify-content: space-between;
    margin-bottom: 0.75rem;
  }
  .muted { color: var(--muted); }
  .small { font-size: 0.88rem; }
  .row-between {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 0.5rem;
  }
  .code-pill {
    background: #0d111a;
    border: 1px solid var(--border);
    padding: 0.15rem 0.5rem;
    border-radius: 6px;
    color: var(--accent);
  }
  .meta-row {
    display: flex;
    gap: 0.4rem;
    flex-wrap: wrap;
    margin-top: 0.6rem;
  }
  .bp-card:hover {
    border-color: var(--accent);
    text-decoration: none;
  }
  .home-shot-link {
    display: block;
    aspect-ratio: 16 / 9;
    border: 1px solid var(--border);
    border-radius: 8px;
    overflow: hidden;
    margin-bottom: 0.65rem;
    background: #090c12;
  }
  .home-shot-img {
    width: 100%;
    height: 100%;
    object-fit: cover;
    display: block;
  }
</style>
