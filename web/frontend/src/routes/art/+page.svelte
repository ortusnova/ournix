<script lang="ts">
  import { onMount } from 'svelte';
  import type { ArtUnit, Catalog, ShellUnit, ThemeUnit, WmUnit } from '$lib/types';

  let catalog = $state<Catalog | null>(null);
  let activeTab = $state<'showcases' | 'themes' | 'building-blocks'>('showcases');
  let filterWm = $state('all');
  let showArtCreator = $state(false);
  let showThemeCreator = $state(false);
  let submitError = $state<string | null>(null);

  let artForm = $state({
    id: '',
    name: '',
    description: '',
    author: '',
    wm: 'niri',
    shell: 'waybar-fuzzel-mako',
    themeChoice: 'nord-frost', // either official id or "t1:<id>"
    apps: ['firefox', 'alacritty'] as string[]
  });

  let themeForm = $state({
    id: '',
    name: '',
    description: '',
    author: '',
    polarity: 'dark',
    bg: '#1e1e2e',
    surface: '#313244',
    fg: '#cdd6f4',
    muted: '#a6adc8',
    accent: '#89b4fa',
    accent2: '#cba6f7',
    success: '#a6e3a1',
    warning: '#f9e2af',
    urgent: '#f38ba8',
    fontUi: 'Noto Sans',
    fontMono: 'JetBrainsMono Nerd Font',
    iconTheme: 'Papirus-Dark',
    cursorTheme: 'Bibata-Modern-Ice',
    rounding: 8,
    kdeColorScheme: 'BreezeDark',
    kdeTheme: 'breeze-dark',
    konsoleColorScheme: 'GreenOnBlack'
  });

  async function refresh() {
    const res = await fetch('/api/catalog');
    if (res.ok) catalog = await res.json();
  }

  onMount(refresh);

  function wmFamilyOf(wmId: string): string {
    const wm = catalog?.wms.find((w) => w.id === wmId);
    return wm?.family || wmId;
  }

  function isShellCompatible(sh: ShellUnit, wmId: string): boolean {
    const fam = wmFamilyOf(wmId);
    return sh.compatibleWms.includes(wmId) || sh.compatibleWms.includes(fam);
  }

  const compatibleFormShells = $derived<ShellUnit[]>(
    (catalog?.shells ?? []).filter((s) => isShellCompatible(s, artForm.wm))
  );

  const allThemes = $derived<ThemeUnit[]>([
    ...(catalog?.themes ?? []),
    ...(catalog?.communityThemes ?? [])
  ]);

  function allArts(): ArtUnit[] {
    if (!catalog) return [];
    const merged = [...catalog.art, ...(catalog.communityArt ?? [])];
    if (filterWm === 'all') return merged;
    return merged.filter((a) => (a.wm ?? a.desktop) === filterWm);
  }

  function composeHrefForArt(art: ArtUnit): string {
    if (art.tier === 1) {
      if (art.wm && art.shell) {
        const params = new URLSearchParams({ wm: art.wm, shell: art.shell });
        if (art.tier1ThemeId) params.set('tier1Theme', art.tier1ThemeId);
        else if (art.theme) params.set('theme', art.theme);
        return `/compose?${params.toString()}`;
      }
      return `/compose?tier1Art=${art.id}`;
    }
    return `/compose?art=${art.id}`;
  }

  async function submitArtComposition() {
    submitError = null;
    const isT1Theme = artForm.themeChoice.startsWith('t1:');
    const body = {
      id: artForm.id,
      name: artForm.name,
      description: artForm.description,
      author: artForm.author || 'community',
      desktop: artForm.wm,
      wm: artForm.wm,
      shell: artForm.shell,
      themeId: isT1Theme ? null : artForm.themeChoice,
      tier1ThemeId: isT1Theme ? artForm.themeChoice.slice(3) : null,
      apps: artForm.apps
    };
    const res = await fetch('/api/art', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify(body)
    });
    if (!res.ok) {
      const err = await res.json();
      submitError = JSON.stringify(err.detail ?? err);
      return;
    }
    showArtCreator = false;
    await refresh();
  }

  async function submitTheme() {
    submitError = null;
    const res = await fetch('/api/themes', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        id: themeForm.id,
        name: themeForm.name,
        description: themeForm.description,
        author: themeForm.author || 'community',
        polarity: themeForm.polarity,
        palette: {
          bg: themeForm.bg,
          surface: themeForm.surface,
          fg: themeForm.fg,
          muted: themeForm.muted,
          accent: themeForm.accent,
          accent2: themeForm.accent2,
          success: themeForm.success,
          warning: themeForm.warning,
          urgent: themeForm.urgent
        },
        fontUi: themeForm.fontUi,
        fontMono: themeForm.fontMono,
        iconTheme: themeForm.iconTheme,
        cursorTheme: themeForm.cursorTheme,
        rounding: Number(themeForm.rounding),
        kdeColorScheme: themeForm.kdeColorScheme,
        kdeTheme: themeForm.kdeTheme,
        konsoleColorScheme: themeForm.konsoleColorScheme
      })
    });
    if (!res.ok) {
      const err = await res.json();
      submitError = JSON.stringify(err.detail ?? err);
      return;
    }
    showThemeCreator = false;
    await refresh();
  }

  async function likeArt(id: string) {
    await fetch(`/api/art/${id}/like`, { method: 'POST' });
    await refresh();
  }

  async function likeTheme(id: string) {
    await fetch(`/api/themes/${id}/like`, { method: 'POST' });
    await refresh();
  }
</script>

<div class="header-row">
  <div>
    <h1>Composable Desktop Art Hub</h1>
    <p class="muted">
      Stack any author's <strong>Visual Theme</strong> onto any compatible
      <strong>Window Manager + Shell/Widget Layout</strong>, or publish your own Tier-1 theme and
      composition safely as schema-validated JSON.
    </p>
  </div>
  <div style="display: flex; gap: 0.5rem; flex-wrap: wrap;">
    <button
      class="btn btn-primary"
      onclick={() => {
        activeTab = 'showcases';
        showThemeCreator = false;
        showArtCreator = !showArtCreator;
      }}
    >
      {showArtCreator ? 'Close Art Creator' : '+ Publish Art Showcase'}
    </button>
    <button
      class="btn"
      onclick={() => {
        activeTab = 'themes';
        showArtCreator = false;
        showThemeCreator = !showThemeCreator;
      }}
    >
      {showThemeCreator ? 'Close Theme Creator' : '+ Publish Visual Theme'}
    </button>
  </div>
</div>

<div class="tabs">
  <button
    class="tab-btn"
    class:active={activeTab === 'showcases'}
    onclick={() => (activeTab = 'showcases')}
  >
    Desktop Art Showcases ({catalog ? catalog.art.length + (catalog.communityArt?.length ?? 0) : 0})
  </button>
  <button
    class="tab-btn"
    class:active={activeTab === 'themes'}
    onclick={() => (activeTab = 'themes')}
  >
    Visual Themes ({allThemes.length})
  </button>
  <button
    class="tab-btn"
    class:active={activeTab === 'building-blocks'}
    onclick={() => (activeTab = 'building-blocks')}
  >
    WMs &amp; Shells ({catalog ? catalog.wms.length + catalog.shells.length : 0})
  </button>
</div>

{#if showArtCreator && catalog}
  <div class="card" style="margin-bottom: 1.5rem;">
    <h3>Compose &amp; Publish Community Desktop Art Showcase</h3>
    <p class="muted small">Pick a Window Manager, a compatible Shell/Layout, and any Visual Theme (including community Tier-1 themes).</p>
    {#if submitError}
      <p style="color: var(--red)">{submitError}</p>
    {/if}
    <div class="grid grid-3">
      <label class="field"><span>Slug ID</span><input type="text" bind:value={artForm.id} placeholder="nordic-niri-remix" /></label>
      <label class="field"><span>Display Name</span><input type="text" bind:value={artForm.name} placeholder="Nordic Niri Remix" /></label>
      <label class="field"><span>Author</span><input type="text" bind:value={artForm.author} placeholder="your-handle" /></label>
      <label class="field">
        <span>Window Manager</span>
        <select
          bind:value={artForm.wm}
          onchange={() => {
            const compat = (catalog?.shells ?? []).filter((s) => isShellCompatible(s, artForm.wm));
            if (compat.length > 0 && !compat.some((s) => s.id === artForm.shell)) {
              artForm.shell = compat[0].id;
            }
          }}
        >
          {#each catalog.wms as wm}<option value={wm.id}>{wm.name}</option>{/each}
        </select>
      </label>
      <label class="field">
        <span>Compatible Shell &amp; Layout</span>
        <select bind:value={artForm.shell}>
          {#each compatibleFormShells as sh}<option value={sh.id}>{sh.name}</option>{/each}
        </select>
      </label>
      <label class="field">
        <span>Visual Theme</span>
        <select bind:value={artForm.themeChoice}>
          <optgroup label="Curated Themes">
            {#each catalog.themes as th}<option value={th.id}>{th.name}</option>{/each}
          </optgroup>
          {#if (catalog.communityThemes?.length ?? 0) > 0}
            <optgroup label="Community Tier-1 Themes">
              {#each catalog.communityThemes ?? [] as th}
                <option value="t1:{th.id}">{th.name} (by {th.author})</option>
              {/each}
            </optgroup>
          {/if}
        </select>
      </label>
    </div>
    <label class="field" style="margin-top: 0.75rem;">
      <span>Description</span>
      <input type="text" bind:value={artForm.description} />
    </label>
    <div style="margin-top: 0.75rem;">
      <strong class="small">Allowlisted Apps</strong>
      <div class="apps-grid">
        {#each catalog.tier1Allowlist.apps as app}
          <label class="chip">
            <input
              type="checkbox"
              checked={artForm.apps.includes(app)}
              onchange={() => {
                artForm.apps = artForm.apps.includes(app)
                  ? artForm.apps.filter((x) => x !== app)
                  : [...artForm.apps, app];
              }}
            />
            <span>{app}</span>
          </label>
        {/each}
      </div>
    </div>
    <div style="margin-top: 1rem;">
      <button class="btn btn-primary" onclick={submitArtComposition}>Publish Art Showcase</button>
    </div>
  </div>
{/if}

{#if showThemeCreator && catalog}
  {@const allow = catalog.tier1ThemeAllowlist}
  <div class="card" style="margin-bottom: 1.5rem;">
    <h3>Create &amp; Publish Stackable Tier-1 Visual Theme</h3>
    <p class="muted small">
      Themes set semantic palette tokens, fonts, icons, cursor, and rounding. They apply cleanly to
      KWin/Plasma, Niri, Hyprland, and terminal sessions.
    </p>
    {#if submitError}
      <p style="color: var(--red)">{submitError}</p>
    {/if}
    <div class="grid grid-3">
      <label class="field"><span>Slug ID</span><input type="text" bind:value={themeForm.id} placeholder="solar-dusk" /></label>
      <label class="field"><span>Display Name</span><input type="text" bind:value={themeForm.name} placeholder="Solar Dusk" /></label>
      <label class="field"><span>Author</span><input type="text" bind:value={themeForm.author} placeholder="your-handle" /></label>
      <label class="field">
        <span>Polarity</span>
        <select bind:value={themeForm.polarity}>
          <option value="dark">dark</option>
          <option value="light">light</option>
        </select>
      </label>
      <label class="field">
        <span>UI Font</span>
        <select bind:value={themeForm.fontUi}>
          {#each allow?.fonts ?? catalog.tier1Allowlist.fonts as f}<option value={f}>{f}</option>{/each}
        </select>
      </label>
      <label class="field">
        <span>Mono Font</span>
        <select bind:value={themeForm.fontMono}>
          {#each allow?.fonts ?? catalog.tier1Allowlist.fonts as f}<option value={f}>{f}</option>{/each}
        </select>
      </label>
      <label class="field">
        <span>Icons</span>
        <select bind:value={themeForm.iconTheme}>
          {#each allow?.iconThemes ?? catalog.tier1Allowlist.iconThemes as ic}<option value={ic}>{ic}</option>{/each}
        </select>
      </label>
      <label class="field">
        <span>Cursor</span>
        <select bind:value={themeForm.cursorTheme}>
          {#each allow?.cursorThemes ?? ['breeze_cursors', 'Bibata-Modern-Ice', 'Bibata-Modern-Classic'] as cur}<option value={cur}>{cur}</option>{/each}
        </select>
      </label>
      <label class="field">
        <span>Corner Radius (px)</span>
        <input type="number" min="0" max="32" bind:value={themeForm.rounding} />
      </label>
    </div>
    <div class="color-grid" style="margin-top: 0.75rem;">
      <label class="color-chip"><span>bg</span><input type="color" bind:value={themeForm.bg} /><code>{themeForm.bg}</code></label>
      <label class="color-chip"><span>surface</span><input type="color" bind:value={themeForm.surface} /><code>{themeForm.surface}</code></label>
      <label class="color-chip"><span>fg</span><input type="color" bind:value={themeForm.fg} /><code>{themeForm.fg}</code></label>
      <label class="color-chip"><span>accent</span><input type="color" bind:value={themeForm.accent} /><code>{themeForm.accent}</code></label>
      <label class="color-chip"><span>accent2</span><input type="color" bind:value={themeForm.accent2} /><code>{themeForm.accent2}</code></label>
      <label class="color-chip"><span>urgent</span><input type="color" bind:value={themeForm.urgent} /><code>{themeForm.urgent}</code></label>
    </div>
    <div
      class="theme-preview"
      style="background: {themeForm.bg}; color: {themeForm.fg}; border-color: {themeForm.accent}; border-radius: {themeForm.rounding}px;"
    >
      <div
        class="preview-bar"
        style="background: {themeForm.surface}; border-bottom: 2px solid {themeForm.accent};"
      >
        <span style="color: {themeForm.accent}; font-weight: 700;">Waybar / Panel</span>
        <span style="color: {themeForm.muted}; font-size: 0.8rem;">{themeForm.fontUi} · {themeForm.fontMono}</span>
      </div>
      <div style="padding: 0.75rem; display: flex; justify-content: space-between; align-items: center;">
        <span>Live Palette Preview ({themeForm.name || themeForm.id || 'Custom'})</span>
        <span
          class="preview-pill"
          style="background: {themeForm.accent2}; color: {themeForm.bg}; border-radius: {themeForm.rounding}px;"
        >
          Focused Window
        </span>
      </div>
    </div>
    <div style="margin-top: 1rem;">
      <button class="btn btn-primary" onclick={submitTheme}>Publish Tier-1 Theme</button>
    </div>
  </div>
{/if}

{#if activeTab === 'showcases'}
  <div class="filters">
    <button class="btn" onclick={() => (filterWm = 'all')}>All WMs</button>
    {#each catalog?.wms ?? [] as w}
      <button class="btn" onclick={() => (filterWm = w.id)}>{w.id}</button>
    {/each}
  </div>

  <div class="grid grid-3">
    {#each allArts() as art}
      <div class="card">
        <div class="row-between">
          <strong>{art.name}</strong>
          <span class="badge badge-{art.cachePolicy}">{art.cachePolicy}</span>
        </div>
        <div class="muted small" style="margin: 0.25rem 0;">
          by {art.author} · {art.tier === 1 ? 'Community' : 'Curated'}
        </div>
        <div class="layer-pills">
          <span class="layer-pill">WM: <strong>{art.wm ?? art.desktop}</strong></span>
          {#if art.shell}<span class="layer-pill">Shell: <strong>{art.shell}</strong></span>{/if}
          {#if art.tier1ThemeId || art.theme}
            <span class="layer-pill">Theme: <strong>{art.tier1ThemeId ?? art.theme}</strong></span>
          {/if}
        </div>
        <p class="muted small">{art.description}</p>
        <div class="swatches" style="margin: 0.65rem 0;">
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
          <a class="btn btn-primary" href={composeHrefForArt(art)}>Use / Remix in Composer</a>
          {#if art.tier === 1}
            <button class="btn" onclick={() => likeArt(art.id)}>&hearts; {art.likesCount ?? 0}</button>
          {/if}
        </div>
      </div>
    {/each}
  </div>
{:else if activeTab === 'themes' && catalog}
  <div class="grid grid-3">
    {#each allThemes as theme}
      <div class="card">
        <div class="row-between">
          <strong>{theme.name}</strong>
          <span class="badge">{theme.polarity} · {theme.tier === 1 ? 'Tier-1' : 'Curated'}</span>
        </div>
        <div class="muted small" style="margin: 0.25rem 0;">
          by {theme.author} · {theme.fonts.ui} / {theme.fonts.mono}
        </div>
        <p class="muted small">{theme.description}</p>
        <div class="swatches" style="margin: 0.65rem 0;">
          {#each theme.swatches as c}
            <span class="swatch" style="background: {c}" title={c}></span>
          {/each}
        </div>
        <div class="chips small muted" style="margin-bottom: 0.85rem;">
          <span>Icons: {theme.icons}</span>
          <span>· Cursor: {theme.cursor}</span>
          <span>· Radius: {theme.rounding}px</span>
        </div>
        <div class="row-between">
          <a
            class="btn btn-primary"
            href={theme.tier === 1 ? `/compose?tier1Theme=${theme.id}` : `/compose?theme=${theme.id}`}
          >
            Stack onto WM &amp; Shell
          </a>
          {#if theme.tier === 1}
            <button class="btn" onclick={() => likeTheme(theme.id)}>&hearts; {theme.likesCount ?? 0}</button>
          {/if}
        </div>
      </div>
    {/each}
  </div>
{:else if activeTab === 'building-blocks' && catalog}
  <h2>Window Managers &amp; Compositors</h2>
  <div class="grid grid-3" style="margin-bottom: 1.5rem;">
    {#each catalog.wms as wm}
      <div class="card">
        <div class="row-between">
          <strong>{wm.name}</strong>
          <span class="badge badge-{wm.cachePolicy}">{wm.cachePolicy}</span>
        </div>
        <div class="muted small">id: <code>{wm.id}</code> · family: <code>{wm.family}</code></div>
        <p class="muted small">{wm.description}</p>
        <a class="btn" href="/compose?wm={wm.id}">Use WM in Composer</a>
      </div>
    {/each}
  </div>

  <h2>Desktop Shells &amp; Widget Layouts</h2>
  <div class="grid grid-2">
    {#each catalog.shells as sh}
      <div class="card">
        <div class="row-between">
          <strong>{sh.name}</strong>
          <span class="badge badge-{sh.cachePolicy}">{sh.cachePolicy}</span>
        </div>
        <div class="layer-pills" style="margin: 0.4rem 0;">
          {#each sh.compatibleWms as cw}
            <span class="layer-pill">WM: <strong>{cw}</strong></span>
          {/each}
        </div>
        <p class="muted small">{sh.description}</p>
        <a
          class="btn btn-primary"
          href="/compose?wm={sh.compatibleWms[0] ?? 'none'}&shell={sh.id}"
        >
          Compose with this Shell
        </a>
      </div>
    {/each}
  </div>
{/if}

<style>
  .header-row {
    display: flex;
    justify-content: space-between;
    align-items: flex-start;
    gap: 1rem;
    flex-wrap: wrap;
    margin-bottom: 1rem;
  }
  .tabs {
    display: flex;
    gap: 0.5rem;
    flex-wrap: wrap;
    margin-bottom: 1rem;
    border-bottom: 1px solid var(--border);
    padding-bottom: 0.65rem;
  }
  .tab-btn {
    background: #101521;
    color: var(--muted);
    border: 1px solid var(--border);
    padding: 0.45rem 0.9rem;
    border-radius: 8px;
    cursor: pointer;
    font-weight: 600;
  }
  .tab-btn.active {
    color: #fff;
    border-color: var(--accent);
    background: rgba(56, 189, 248, 0.14);
  }
  .field {
    display: flex;
    flex-direction: column;
    gap: 0.3rem;
    font-size: 0.86rem;
    font-weight: 600;
  }
  .muted { color: var(--muted); }
  .small { font-size: 0.84rem; }
  .filters { display: flex; gap: 0.5rem; margin-bottom: 1rem; flex-wrap: wrap; }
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
  .layer-pills {
    display: flex;
    flex-wrap: wrap;
    gap: 0.35rem;
    margin: 0.4rem 0;
  }
  .layer-pill {
    font-size: 0.76rem;
    background: #0d111a;
    border: 1px solid var(--border);
    padding: 0.12rem 0.45rem;
    border-radius: 6px;
  }
  .color-grid {
    display: flex;
    flex-wrap: wrap;
    gap: 0.6rem;
  }
  .color-chip {
    display: inline-flex;
    align-items: center;
    gap: 0.4rem;
    padding: 0.3rem 0.6rem;
    border: 1px solid var(--border);
    border-radius: 8px;
    background: #101521;
    font-size: 0.82rem;
  }
  .theme-preview {
    margin-top: 0.85rem;
    border: 2px solid;
    overflow: hidden;
  }
  .preview-bar {
    display: flex;
    justify-content: space-between;
    padding: 0.4rem 0.75rem;
    font-size: 0.85rem;
  }
  .preview-pill {
    padding: 0.2rem 0.6rem;
    font-size: 0.8rem;
    font-weight: 700;
  }
</style>
