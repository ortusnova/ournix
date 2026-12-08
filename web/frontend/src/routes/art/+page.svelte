<script lang="ts">
  import { onMount } from 'svelte';
  import type { ArtUnit, Catalog } from '$lib/types';

  let catalog = $state<Catalog | null>(null);
  let filterDesktop = $state('all');
  let showCreator = $state(false);
  let submitError = $state<string | null>(null);

  let form = $state({
    id: '',
    name: '',
    description: '',
    author: '',
    desktop: 'plasma6',
    colorScheme: 'BreezeDark',
    theme: 'breeze-dark',
    iconTheme: 'breeze-dark',
    fontMono: 'JetBrainsMono Nerd Font',
    fontUi: 'Noto Sans',
    konsoleColorScheme: 'GreenOnBlack',
    shell: 'zsh-bullet-train',
    paletteStr: '#1b1e20, #232629, #38bdf8, #34d399',
    apps: ['firefox', 'alacritty', 'konsole'] as string[]
  });

  async function refresh() {
    const res = await fetch('/api/catalog');
    if (res.ok) catalog = await res.json();
  }

  onMount(refresh);

  function allArts(): ArtUnit[] {
    if (!catalog) return [];
    const merged = [...catalog.art, ...(catalog.communityArt ?? [])];
    if (filterDesktop === 'all') return merged;
    return merged.filter((a) => a.desktop === filterDesktop);
  }

  async function submitArt() {
    submitError = null;
    const palette = form.paletteStr
      .split(',')
      .map((s) => s.trim())
      .filter(Boolean);
    const res = await fetch('/api/art', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        id: form.id,
        name: form.name,
        description: form.description,
        author: form.author || 'community',
        desktop: form.desktop,
        colorScheme: form.colorScheme,
        theme: form.theme,
        iconTheme: form.iconTheme,
        fontMono: form.fontMono,
        fontUi: form.fontUi,
        konsoleColorScheme: form.konsoleColorScheme,
        shell: form.shell,
        palette,
        apps: form.apps
      })
    });
    if (!res.ok) {
      const body = await res.json();
      submitError = JSON.stringify(body.detail ?? body);
      return;
    }
    showCreator = false;
    await refresh();
  }

  async function likeArt(id: string) {
    await fetch(`/api/art/${id}/like`, { method: 'POST' });
    await refresh();
  }
</script>

<div class="header-row">
  <div>
    <h1>Desktop Art Gallery</h1>
    <p class="muted">
      Hardware-free desktop aesthetics (window manager + theme + curated apps). Tier-1 Community
      packs are pure schema-validated JSON rendered safely by Ournix.
    </p>
  </div>
  <button class="btn btn-primary" onclick={() => (showCreator = !showCreator)}>
    {showCreator ? 'Close Creator' : '+ Publish Tier-1 Art Pack'}
  </button>
</div>

{#if showCreator && catalog}
  <div class="card" style="margin-bottom: 1.5rem;">
    <h3>Create & Publish Community Tier-1 Art Pack</h3>
    {#if submitError}
      <p style="color: var(--red)">{submitError}</p>
    {/if}
    <div class="grid grid-3">
      <label><span>Slug ID (lowercase-hyphens)</span><input type="text" bind:value={form.id} placeholder="nordic-glow" /></label>
      <label><span>Display Name</span><input type="text" bind:value={form.name} placeholder="Nordic Glow" /></label>
      <label><span>Author</span><input type="text" bind:value={form.author} placeholder="your-handle" /></label>
      <label>
        <span>Desktop</span>
        <select bind:value={form.desktop}>
          {#each catalog.tier1Allowlist.desktops as d}<option value={d}>{d}</option>{/each}
        </select>
      </label>
      <label>
        <span>Color Scheme</span>
        <select bind:value={form.colorScheme}>
          {#each catalog.tier1Allowlist.colorSchemes as cs}<option value={cs}>{cs}</option>{/each}
        </select>
      </label>
      <label>
        <span>Monospace Font</span>
        <select bind:value={form.fontMono}>
          {#each catalog.tier1Allowlist.fonts as f}<option value={f}>{f}</option>{/each}
        </select>
      </label>
    </div>
    <label style="display: block; margin-top: 0.75rem;">
      <span>Description</span>
      <input type="text" bind:value={form.description} />
    </label>
    <label style="display: block; margin-top: 0.75rem;">
      <span>Palette (comma-separated hex colors)</span>
      <input type="text" bind:value={form.paletteStr} />
    </label>
    <div style="margin-top: 0.75rem;">
      <strong style="font-size: 0.9rem;">Allowlisted Apps</strong>
      <div class="apps-grid">
        {#each catalog.tier1Allowlist.apps as app}
          <label class="chip">
            <input
              type="checkbox"
              checked={form.apps.includes(app)}
              onchange={() => {
                form.apps = form.apps.includes(app)
                  ? form.apps.filter((x) => x !== app)
                  : [...form.apps, app];
              }}
            />
            <span>{app}</span>
          </label>
        {/each}
      </div>
    </div>
    <div style="margin-top: 1rem;">
      <button class="btn btn-primary" onclick={submitArt}>Publish Art Pack</button>
    </div>
  </div>
{/if}

<div class="filters">
  <button class="btn" onclick={() => (filterDesktop = 'all')}>All</button>
  <button class="btn" onclick={() => (filterDesktop = 'plasma6')}>Plasma 6</button>
  <button class="btn" onclick={() => (filterDesktop = 'none')}>Minimal / Terminal</button>
</div>

<div class="grid grid-3">
  {#each allArts() as art}
    <div class="card">
      <div class="row-between">
        <strong>{art.name}</strong>
        <span class="badge badge-{art.cachePolicy}">{art.cachePolicy}</span>
      </div>
      <div class="muted small" style="margin: 0.25rem 0;">
        by {art.author} · {art.desktop} {art.tier === 1 ? '· Community Tier-1' : '· Curated'}
      </div>
      <p class="muted small">{art.description}</p>
      <div class="swatches" style="margin: 0.75rem 0;">
        {#each art.preview.palette as c}
          <span class="swatch" style="background: {c}" title={c}></span>
        {/each}
      </div>
      <div class="chips" style="margin-bottom: 0.85rem;">
        {#each art.preview.apps as app}
          <span class="badge">{app}</span>
        {/each}
      </div>
      <div class="row-between">
        <a
          class="btn btn-primary"
          href={art.tier === 1 ? `/compose?tier1Art=${art.id}` : `/compose?art=${art.id}`}
        >
          Use in Composer
        </a>
        {#if art.tier === 1}
          <button class="btn" onclick={() => likeArt(art.id)}>
            &hearts; {art.likesCount ?? 0}
          </button>
        {/if}
      </div>
    </div>
  {/each}
</div>

<style>
  .header-row {
    display: flex;
    justify-content: space-between;
    align-items: flex-start;
    gap: 1rem;
    flex-wrap: wrap;
    margin-bottom: 1rem;
  }
  .muted { color: var(--muted); }
  .small { font-size: 0.85rem; }
  .filters { display: flex; gap: 0.5rem; margin-bottom: 1rem; }
  .row-between { display: flex; justify-content: space-between; align-items: center; gap: 0.5rem; }
  .apps-grid { display: flex; flex-wrap: wrap; gap: 0.45rem; margin-top: 0.4rem; }
  .chip {
    display: inline-flex;
    align-items: center;
    gap: 0.35rem;
    padding: 0.25rem 0.6rem;
    border: 1px solid var(--border);
    border-radius: 999px;
    font-size: 0.82rem;
    background: #101521;
  }
  .chips { display: flex; flex-wrap: wrap; gap: 0.35rem; }
</style>
