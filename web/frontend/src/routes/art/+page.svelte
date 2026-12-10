<script lang="ts">
  import { onMount } from 'svelte';
  import DesktopPreview from '$lib/components/DesktopPreview.svelte';
  import type { ArtUnit, Catalog, ShellUnit, ThemePalette, ThemeUnit } from '$lib/types';

  const SHELL_PREVIEW_PRESETS: { id: string; wm: string; label: string }[] = [
    { id: 'plasma-top-3col', wm: 'kwin-arches-patched', label: 'Plasma 3-Col' },
    { id: 'plasma-minimal', wm: 'kwin', label: 'Plasma Stock' },
    { id: 'waybar-fuzzel-mako', wm: 'niri', label: 'Niri + Waybar' },
    { id: 'waybar-fuzzel-mako', wm: 'hyprland', label: 'Hyprland + Waybar' },
    { id: 'terminal-tmux-zsh', wm: 'none', label: 'Terminal Tmux' }
  ];

  let catalog = $state<Catalog | null>(null);
  let activeTab = $state<'showcases' | 'themes' | 'building-blocks'>('showcases');
  let filterWm = $state('all');
  let showArtCreator = $state(false);
  let showThemeCreator = $state(false);
  let submitError = $state<string | null>(null);
  let themePreviewIdx = $state(2); // Default preview shell: Niri + Waybar

  // Lightbox modal state
  let lightboxArt = $state<ArtUnit | null>(null);
  let lightboxShotIdx = $state(0);

  // Screenshot uploader state in Art Creator
  let uploadingShot = $state(false);
  let uploadError = $state<string | null>(null);
  let manualShotUrl = $state('');

  let artForm = $state({
    id: '',
    name: '',
    description: '',
    author: '',
    wm: 'niri',
    shell: 'waybar-fuzzel-mako',
    themeChoice: 'nord-frost',
    apps: ['firefox', 'alacritty'] as string[],
    screenshots: [] as string[]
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

  const activeThemePreviewPreset = $derived(
    SHELL_PREVIEW_PRESETS[themePreviewIdx] ?? SHELL_PREVIEW_PRESETS[0]
  );

  function allArts(): ArtUnit[] {
    if (!catalog) return [];
    const merged = [...catalog.art, ...(catalog.communityArt ?? [])];
    if (filterWm === 'all') return merged;
    return merged.filter((a) => (a.wm ?? a.desktop) === filterWm);
  }

  function paletteForArt(art: ArtUnit): Partial<ThemePalette> {
    const tId = art.tier1ThemeId ?? art.theme;
    const found = allThemes.find((t) => t.id === tId);
    if (found?.palette) return found.palette;
    const sw = art.preview.palette ?? [];
    return {
      bg: sw[0] ?? '#1b1e20',
      surface: sw[1] ?? '#232629',
      accent: sw[2] ?? '#3daee9',
      accent2: sw[3] ?? '#2ecc71',
      fg: '#eceff4'
    };
  }

  function paletteForChoice(choice: string): ThemeUnit | undefined {
    const id = choice.startsWith('t1:') ? choice.slice(3) : choice;
    return allThemes.find((t) => t.id === id);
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

  function openLightbox(art: ArtUnit) {
    lightboxArt = art;
    lightboxShotIdx = 0;
  }

  function closeLightbox() {
    lightboxArt = null;
  }

  async function handleScreenshotUpload(event: Event) {
    const input = event.currentTarget as HTMLInputElement;
    const file = input.files?.[0];
    if (!file) return;
    uploadingShot = true;
    uploadError = null;
    try {
      const fd = new FormData();
      fd.append('file', file);
      const res = await fetch('/api/uploads/screenshot', {
        method: 'POST',
        body: fd
      });
      if (!res.ok) {
        const err = await res.json();
        uploadError = JSON.stringify(err.detail ?? err);
        return;
      }
      const body = await res.json();
      artForm.screenshots = [...artForm.screenshots, body.url];
    } catch (e) {
      uploadError = String(e);
    } finally {
      uploadingShot = false;
      input.value = '';
    }
  }

  function addManualScreenshotUrl() {
    const u = manualShotUrl.trim();
    if (!u) return;
    artForm.screenshots = [...artForm.screenshots, u];
    manualShotUrl = '';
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
      apps: artForm.apps,
      screenshots: artForm.screenshots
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
    artForm.screenshots = [];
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

<svelte:window
  onkeydown={(e) => {
    if (e.key === 'Escape' && lightboxArt) closeLightbox();
  }}
/>

<div class="header-row">
  <div>
    <h1>Composable Desktop Art Hub</h1>
    <p class="muted">
      Explore pack screenshots, preview any <strong>Visual Theme</strong> live across WMs &amp;
      Shells, or publish your own Tier-1 theme and composition with custom screenshots.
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
  {@const chosenTheme = paletteForChoice(artForm.themeChoice)}
  <div class="card" style="margin-bottom: 1.5rem;">
    <h3>Compose &amp; Publish Community Desktop Art Showcase</h3>
    <p class="muted small">
      Pick a Window Manager, a compatible Shell/Layout, and any Visual Theme, then optionally upload
      PNG/JPEG/WebP screenshots.
    </p>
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

    <div class="grid grid-2" style="margin-top: 0.75rem;">
      <div>
        <label class="field">
          <span>Description</span>
          <input type="text" bind:value={artForm.description} />
        </label>
        <div style="margin-top: 0.75rem;">
          <strong class="small">Screenshots (optional — fallback renders live preview)</strong>
          {#if uploadError}
            <p style="color: var(--red)" class="small">{uploadError}</p>
          {/if}
          <div style="display: flex; gap: 0.5rem; align-items: center; margin-top: 0.35rem; flex-wrap: wrap;">
            <label class="btn" style="cursor: pointer;">
              {uploadingShot ? 'Uploading...' : 'Upload PNG/JPG/WebP'}
              <input
                type="file"
                accept="image/png,image/jpeg,image/webp"
                style="display: none;"
                onchange={handleScreenshotUpload}
              />
            </label>
            <input
              type="text"
              style="flex: 1; min-width: 180px;"
              bind:value={manualShotUrl}
              placeholder="or paste https://... screenshot URL"
            />
            <button type="button" class="btn" onclick={addManualScreenshotUrl}>Add URL</button>
          </div>
          {#if artForm.screenshots.length > 0}
            <div class="shot-thumbs">
              {#each artForm.screenshots as url, idx}
                <div class="shot-thumb">
                  <img src={url} alt="Uploaded preview {idx + 1}" />
                  <button
                    type="button"
                    class="remove-shot"
                    onclick={() => (artForm.screenshots = artForm.screenshots.filter((_, i) => i !== idx))}
                  >
                    &times;
                  </button>
                </div>
              {/each}
            </div>
          {/if}
        </div>
      </div>
      <div>
        <strong class="small">Live Preview ({artForm.wm} + {artForm.shell})</strong>
        <div class="preview-frame" style="margin-top: 0.35rem;">
          <DesktopPreview
            wm={artForm.wm}
            shell={artForm.shell}
            palette={chosenTheme?.palette ?? {}}
            rounding={chosenTheme?.rounding ?? 6}
            fontUi={chosenTheme?.fonts?.ui ?? 'Noto Sans'}
            fontMono={chosenTheme?.fonts?.mono ?? 'JetBrainsMono Nerd Font'}
            label={artForm.name || chosenTheme?.name || artForm.wm}
          />
        </div>
      </div>
    </div>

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
      Themes set semantic palette tokens, fonts, icons, cursor, and rounding. Preview updates live
      across shells as you edit colors.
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
    <div style="margin-top: 0.9rem; max-width: 560px;">
      <DesktopPreview
        wm={activeThemePreviewPreset.wm}
        shell={activeThemePreviewPreset.id}
        palette={{
          bg: themeForm.bg,
          surface: themeForm.surface,
          fg: themeForm.fg,
          muted: themeForm.muted,
          accent: themeForm.accent,
          accent2: themeForm.accent2,
          success: themeForm.success,
          warning: themeForm.warning,
          urgent: themeForm.urgent
        }}
        rounding={Number(themeForm.rounding)}
        fontUi={themeForm.fontUi}
        fontMono={themeForm.fontMono}
        label={themeForm.name || themeForm.id || 'Live Preview'}
      />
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
      {@const primaryShot = art.preview.screenshots?.[0]}
      <div class="card showcase-card">
        <button
          type="button"
          class="preview-trigger"
          onclick={() => openLightbox(art)}
          title="Click to inspect full screenshot"
        >
          {#if primaryShot}
            <img src={primaryShot} alt="{art.name} desktop screenshot" class="shot-img" />
          {:else}
            <DesktopPreview
              wm={art.wm ?? art.desktop}
              shell={art.shell ?? 'plasma-minimal'}
              palette={paletteForArt(art)}
              label={art.name}
            />
          {/if}
          <span class="zoom-pill">Inspect &nearr;</span>
        </button>

        <div class="row-between" style="margin-top: 0.65rem;">
          <strong>{art.name}</strong>
          <span class="badge badge-{art.cachePolicy}">{art.cachePolicy}</span>
        </div>
        <div class="muted small" style="margin: 0.2rem 0;">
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
        <div class="swatches" style="margin: 0.55rem 0;">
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
          <a class="btn btn-primary" href={composeHrefForArt(art)}>Use / Remix</a>
          <button class="btn" onclick={() => openLightbox(art)}>Preview</button>
          {#if art.tier === 1}
            <button class="btn" onclick={() => likeArt(art.id)}>&hearts; {art.likesCount ?? 0}</button>
          {/if}
        </div>
      </div>
    {/each}
  </div>
{:else if activeTab === 'themes' && catalog}
  <div class="filters" style="align-items: center;">
    <span class="muted small" style="font-weight: 600;">Preview on shell:</span>
    {#each SHELL_PREVIEW_PRESETS as preset, idx}
      <button
        class="btn"
        class:btn-primary={themePreviewIdx === idx}
        onclick={() => (themePreviewIdx = idx)}
      >
        {preset.label}
      </button>
    {/each}
  </div>

  <div class="grid grid-3">
    {#each allThemes as theme}
      <div class="card">
        <div class="preview-frame" style="margin-bottom: 0.65rem;">
          <DesktopPreview
            wm={activeThemePreviewPreset.wm}
            shell={activeThemePreviewPreset.id}
            palette={theme.palette}
            rounding={theme.rounding}
            fontUi={theme.fonts?.ui}
            fontMono={theme.fonts?.mono}
            label={theme.name}
          />
        </div>
        <div class="row-between">
          <strong>{theme.name}</strong>
          <span class="badge">{theme.polarity} · {theme.tier === 1 ? 'Tier-1' : 'Curated'}</span>
        </div>
        <div class="muted small" style="margin: 0.25rem 0;">
          by {theme.author} · {theme.fonts.ui} / {theme.fonts.mono}
        </div>
        <p class="muted small">{theme.description}</p>
        <div class="swatches" style="margin: 0.55rem 0;">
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
            href={theme.tier === 1
              ? `/compose?wm=${activeThemePreviewPreset.wm}&shell=${activeThemePreviewPreset.id}&tier1Theme=${theme.id}`
              : `/compose?wm=${activeThemePreviewPreset.wm}&shell=${activeThemePreviewPreset.id}&theme=${theme.id}`}
          >
            Stack onto {activeThemePreviewPreset.label}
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
      {@const previewWm = sh.compatibleWms[0] ?? 'kwin'}
      <div class="card">
        <div class="preview-frame" style="margin-bottom: 0.65rem;">
          <DesktopPreview
            wm={previewWm}
            shell={sh.id}
            palette={allThemes[0]?.palette ?? {}}
            label={sh.name}
          />
        </div>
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

{#if lightboxArt}
  {@const shots = lightboxArt.preview.screenshots ?? []}
  <div
    class="lightbox-backdrop"
    role="presentation"
    onclick={(e) => {
      if (e.target === e.currentTarget) closeLightbox();
    }}
  >
    <div class="lightbox-card" role="dialog" aria-modal="true" aria-label={lightboxArt.name}>
      <div class="row-between" style="margin-bottom: 0.75rem;">
        <div>
          <h2 style="margin: 0;">{lightboxArt.name}</h2>
          <div class="muted small">
            by {lightboxArt.author} · {lightboxArt.tier === 1 ? 'Community Showcase' : 'Curated Showcase'}
          </div>
        </div>
        <button class="btn" onclick={closeLightbox}>&times; Close (Esc)</button>
      </div>

      <div class="lightbox-stage">
        {#if shots.length > 0}
          <img
            src={shots[lightboxShotIdx] ?? shots[0]}
            alt="{lightboxArt.name} screenshot"
            class="lightbox-img"
          />
        {:else}
          <DesktopPreview
            wm={lightboxArt.wm ?? lightboxArt.desktop}
            shell={lightboxArt.shell ?? 'plasma-minimal'}
            palette={paletteForArt(lightboxArt)}
            label={lightboxArt.name}
          />
        {/if}
      </div>

      {#if shots.length > 1}
        <div class="shot-thumbs" style="margin-top: 0.65rem;">
          {#each shots as s, i}
            <button
              type="button"
              class="shot-thumb-btn"
              class:active={lightboxShotIdx === i}
              onclick={() => (lightboxShotIdx = i)}
            >
              <img src={s} alt="Thumbnail {i + 1}" />
            </button>
          {/each}
        </div>
      {/if}

      <p style="margin: 0.85rem 0;">{lightboxArt.description}</p>
      <div class="row-between" style="flex-wrap: wrap; gap: 0.75rem;">
        <div class="layer-pills">
          <span class="layer-pill">WM: <strong>{lightboxArt.wm ?? lightboxArt.desktop}</strong></span>
          {#if lightboxArt.shell}<span class="layer-pill">Shell: <strong>{lightboxArt.shell}</strong></span>{/if}
          {#if lightboxArt.tier1ThemeId || lightboxArt.theme}
            <span class="layer-pill">Theme: <strong>{lightboxArt.tier1ThemeId ?? lightboxArt.theme}</strong></span>
          {/if}
          <span class="layer-pill">Fonts: <strong>{lightboxArt.preview.fonts.join(', ')}</strong></span>
        </div>
        <a class="btn btn-primary" href={composeHrefForArt(lightboxArt)}>Use / Remix in Composer</a>
      </div>
    </div>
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
  .preview-frame {
    border: 1px solid var(--border);
    border-radius: 10px;
    overflow: hidden;
    background: #090c12;
    aspect-ratio: 16 / 9;
  }
  .preview-trigger {
    position: relative;
    display: block;
    width: 100%;
    padding: 0;
    border: 1px solid var(--border);
    border-radius: 10px;
    overflow: hidden;
    background: #090c12;
    aspect-ratio: 16 / 9;
    cursor: zoom-in;
  }
  .preview-trigger:hover {
    border-color: var(--accent);
  }
  .shot-img {
    width: 100%;
    height: 100%;
    object-fit: cover;
    display: block;
  }
  .zoom-pill {
    position: absolute;
    right: 8px;
    bottom: 8px;
    background: rgba(11, 15, 25, 0.82);
    color: #fff;
    border: 1px solid var(--border);
    border-radius: 6px;
    padding: 0.15rem 0.45rem;
    font-size: 0.74rem;
    font-weight: 600;
  }
  .shot-thumbs {
    display: flex;
    gap: 0.5rem;
    flex-wrap: wrap;
    margin-top: 0.5rem;
  }
  .shot-thumb {
    position: relative;
    width: 96px;
    height: 54px;
    border: 1px solid var(--border);
    border-radius: 6px;
    overflow: hidden;
  }
  .shot-thumb img,
  .shot-thumb-btn img {
    width: 100%;
    height: 100%;
    object-fit: cover;
    display: block;
  }
  .remove-shot {
    position: absolute;
    top: 2px;
    right: 2px;
    background: rgba(0, 0, 0, 0.75);
    color: #fff;
    border: none;
    border-radius: 999px;
    width: 18px;
    height: 18px;
    line-height: 16px;
    cursor: pointer;
  }
  .shot-thumb-btn {
    width: 112px;
    height: 63px;
    padding: 0;
    border: 2px solid var(--border);
    border-radius: 6px;
    overflow: hidden;
    background: #090c12;
    cursor: pointer;
  }
  .shot-thumb-btn.active {
    border-color: var(--accent);
  }
  .lightbox-backdrop {
    position: fixed;
    inset: 0;
    background: rgba(5, 8, 15, 0.84);
    z-index: 60;
    display: flex;
    align-items: center;
    justify-content: center;
    padding: 1.5rem;
  }
  .lightbox-card {
    background: var(--bg-card);
    border: 1px solid var(--accent);
    border-radius: 12px;
    padding: 1.25rem;
    max-width: 1060px;
    width: 100%;
    max-height: 92vh;
    overflow-y: auto;
  }
  .lightbox-stage {
    border: 1px solid var(--border);
    border-radius: 10px;
    overflow: hidden;
    background: #090c12;
  }
  .lightbox-img {
    width: 100%;
    max-height: 66vh;
    object-fit: contain;
    display: block;
  }
</style>
