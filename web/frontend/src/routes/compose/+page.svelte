<script lang="ts">
  import { onMount } from 'svelte';
  import { goto } from '$app/navigation';
  import { page } from '$app/stores';
  import DesktopPreview from '$lib/components/DesktopPreview.svelte';
  import type {
    ArtUnit,
    BlueprintResponse,
    BlueprintSpec,
    Catalog,
    PlatformFamily,
    PlatformUnit,
    ShellUnit,
    ThemeUnit,
    ValidationResponse
  } from '$lib/types';

  const FAMILY_META: { id: PlatformFamily; label: string; subtitle: string; defaultPlatform: string }[] = [
    {
      id: 'amd64',
      label: 'amd64 (x86_64)',
      subtitle: 'PCs, servers, ThinkPads & x86_64 VMs',
      defaultPlatform: 'x86_64-systemd-boot'
    },
    {
      id: 'aarch64',
      label: 'aarch64 (ARM64)',
      subtitle: 'Generic ARM64 UEFI servers, SBCs & KVM VMs',
      defaultPlatform: 'aarch64-systemd-boot'
    },
    {
      id: 'apple-silicon',
      label: 'Apple Silicon',
      subtitle: 'M1/M2/M3/M4 Macs (Asahi m1n1 -> U-Boot)',
      defaultPlatform: 'apple-silicon'
    }
  ];

  let catalog = $state<Catalog | null>(null);
  let bpName = $state('My Ournix Workstation');
  let bpDescription = $state('Tailored multi-axis NixOS blueprint');
  let bpAuthor = $state('brian');

  let spec = $state<BlueprintSpec>({
    platform: 'x86_64-systemd-boot',
    machine: null,
    quirks: [],
    compute: [],
    profile: 'workstation-dev',
    art: 'midnight-plasma',
    tier1ArtId: null,
    wm: 'kwin',
    shell: 'plasma-minimal',
    theme: 'midnight-breeze',
    tier1ThemeId: null,
    modules: [],
    diskLayout: 'single-disk-btrfs'
  });

  let validation = $state<ValidationResponse | null>(null);
  let saving = $state(false);
  let errorMsg = $state<string | null>(null);

  const selectedPlatform = $derived<PlatformUnit | null>(
    catalog?.platforms.find((p) => p.id === spec.platform) ?? null
  );

  const selectedFamily = $derived<PlatformFamily>(selectedPlatform?.family ?? 'amd64');
  const targetSystem = $derived<string>(selectedPlatform?.system ?? 'x86_64-linux');

  function supportsCurrentSystem(unit: { platforms?: string[] }): boolean {
    if (!unit.platforms || unit.platforms.length === 0) return true;
    return unit.platforms.includes(targetSystem);
  }

  function wmFamilyOf(wmId: string): string {
    const unit = catalog?.wms.find((w) => w.id === wmId);
    return unit?.family || wmId;
  }

  function isShellCompatible(shellUnit: ShellUnit, wmId: string): boolean {
    const fam = wmFamilyOf(wmId);
    return shellUnit.compatibleWms.includes(wmId) || shellUnit.compatibleWms.includes(fam);
  }

  const activeWmId = $derived<string>(spec.wm ?? validation?.effectiveWm ?? 'kwin');

  const familyPlatforms = $derived(
    (catalog?.platforms ?? []).filter((p) => p.family === selectedFamily)
  );
  const compatibleProfiles = $derived((catalog?.profiles ?? []).filter(supportsCurrentSystem));
  const compatibleWms = $derived((catalog?.wms ?? []).filter(supportsCurrentSystem));
  const compatibleShells = $derived(
    (catalog?.shells ?? []).filter(
      (s) => supportsCurrentSystem(s) && isShellCompatible(s, activeWmId)
    )
  );
  const allThemes = $derived<ThemeUnit[]>([
    ...((catalog?.themes ?? []).filter(supportsCurrentSystem)),
    ...((catalog?.communityThemes ?? []).filter(supportsCurrentSystem))
  ]);
  const compatibleShowcases = $derived<ArtUnit[]>([
    ...((catalog?.art ?? []).filter(supportsCurrentSystem)),
    ...((catalog?.communityArt ?? []).filter(supportsCurrentSystem))
  ]);
  const compatibleCompute = $derived((catalog?.compute ?? []).filter(supportsCurrentSystem));
  const compatibleModules = $derived((catalog?.modules ?? []).filter(supportsCurrentSystem));
  const compatibleMachines = $derived((catalog?.machines ?? []).filter(supportsCurrentSystem));
  const compatibleDiskLayouts = $derived((catalog?.diskLayouts ?? []).filter(supportsCurrentSystem));

  const activeThemeUnit = $derived<ThemeUnit | null>(
    spec.tier1ThemeId
      ? (catalog?.communityThemes ?? []).find((t) => t.id === spec.tier1ThemeId) ?? null
      : allThemes.find((t) => t.id === spec.theme) ?? null
  );

  const matchingCuratedArt = $derived<ArtUnit | null>(
    spec.art && !spec.tier1ThemeId
      ? (catalog?.art ?? []).find(
          (a) =>
            a.id === spec.art &&
            (a.wm ?? null) === spec.wm &&
            (a.shell ?? null) === spec.shell &&
            (a.theme ?? null) === spec.theme
        ) ?? null
      : null
  );

  function ensureShellCompatibleWithWm(wmId: string) {
    if (!catalog) return;
    const okShells = catalog.shells.filter(
      (s) => supportsCurrentSystem(s) && isShellCompatible(s, wmId)
    );
    if (okShells.length > 0 && !okShells.some((s) => s.id === spec.shell)) {
      spec.shell = okShells[0].id;
    }
  }

  function applyArtPreset(artUnit: ArtUnit) {
    if (artUnit.tier === 1) {
      spec.art = null;
      spec.tier1ArtId = artUnit.id;
      spec.wm = artUnit.wm ?? null;
      spec.shell = artUnit.shell ?? null;
      spec.theme = artUnit.tier1ThemeId ? null : (artUnit.theme ?? null);
      spec.tier1ThemeId = artUnit.tier1ThemeId ?? null;
    } else {
      spec.tier1ArtId = null;
      spec.art = artUnit.id;
      spec.wm = artUnit.wm ?? 'none';
      spec.shell = artUnit.shell ?? 'terminal-tmux-zsh';
      spec.theme = artUnit.theme ?? 'midnight-breeze';
      spec.tier1ThemeId = null;
    }
  }

  function pruneIncompatibleForSystem(nextSystem: string) {
    if (!catalog) return;
    const ok = (u: { platforms?: string[] }) =>
      !u.platforms || u.platforms.length === 0 || u.platforms.includes(nextSystem);

    spec.compute = spec.compute.filter((id) => {
      const unit = catalog!.compute.find((c) => c.id === id);
      return unit ? ok(unit) : false;
    });
    spec.modules = spec.modules.filter((id) => {
      const unit = catalog!.modules.find((m) => m.id === id);
      return unit ? ok(unit) : false;
    });
    spec.quirks = spec.quirks.filter((id) => {
      const unit = catalog!.quirks.find((q) => q.id === id);
      return unit ? ok(unit) : false;
    });
    if (spec.machine) {
      const m = catalog.machines.find((x) => x.id === spec.machine);
      if (!m || !ok(m)) spec.machine = null;
    }
    const curProf = catalog.profiles.find((p) => p.id === spec.profile);
    if (!curProf || !ok(curProf)) {
      const fallback = catalog.profiles.find(ok);
      if (fallback) spec.profile = fallback.id;
    }
    if (spec.wm) {
      const curWm = catalog.wms.find((w) => w.id === spec.wm);
      if (!curWm || !ok(curWm)) {
        spec.wm = 'kwin';
        spec.art = null;
        ensureShellCompatibleWithWm('kwin');
      }
    }
    if (spec.art && !spec.tier1ArtId) {
      const curArt = catalog.art.find((a) => a.id === spec.art);
      if (!curArt || !ok(curArt)) {
        spec.art = null;
      }
    }
    const curDl = catalog.diskLayouts.find((d) => d.id === spec.diskLayout);
    if (!curDl || !ok(curDl)) {
      const fallback = catalog.diskLayouts.find(ok);
      if (fallback) spec.diskLayout = fallback.id;
    }
  }

  function selectPlatformFamily(family: PlatformFamily) {
    const meta = FAMILY_META.find((f) => f.id === family);
    const nextPlat =
      catalog?.platforms.find((p) => p.id === meta?.defaultPlatform) ??
      catalog?.platforms.find((p) => p.family === family);
    if (nextPlat) {
      spec.platform = nextPlat.id;
      pruneIncompatibleForSystem(nextPlat.system);
      if (family === 'apple-silicon' && !spec.machine) {
        spec.machine = 'apple-silicon-mac';
      }
      revalidate();
    }
  }

  async function revalidate() {
    const res = await fetch('/api/validate', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify(spec)
    });
    if (res.ok) {
      validation = await res.json();
    }
  }

  onMount(async () => {
    const catRes = await fetch('/api/catalog');
    if (catRes.ok) {
      catalog = await catRes.json();
    }

    const artParam = $page.url.searchParams.get('art');
    const tier1Param = $page.url.searchParams.get('tier1Art');
    const wmParam = $page.url.searchParams.get('wm');
    const shellParam = $page.url.searchParams.get('shell');
    const themeParam = $page.url.searchParams.get('theme');
    const tier1ThemeParam = $page.url.searchParams.get('tier1Theme');
    const forkParam = $page.url.searchParams.get('fork');

    if (forkParam) {
      const forkRes = await fetch(`/api/blueprints/${forkParam}`);
      if (forkRes.ok) {
        const src: BlueprintResponse = await forkRes.json();
        bpName = `${src.name} (Remix)`;
        bpDescription = src.description;
        spec = { ...spec, ...src.spec };
      }
    } else {
      if (tier1Param) {
        spec.art = null;
        spec.tier1ArtId = tier1Param;
      } else if (artParam && catalog) {
        const preset = catalog.art.find((a) => a.id === artParam);
        if (preset) applyArtPreset(preset);
      }

      if (wmParam) {
        spec.art = null;
        spec.tier1ArtId = null;
        spec.wm = wmParam;
        ensureShellCompatibleWithWm(wmParam);
      }
      if (shellParam) {
        spec.art = null;
        spec.tier1ArtId = null;
        spec.shell = shellParam;
      }
      if (tier1ThemeParam) {
        spec.tier1ThemeId = tier1ThemeParam;
        spec.theme = null;
      } else if (themeParam) {
        spec.tier1ThemeId = null;
        spec.theme = themeParam;
      }
    }

    await revalidate();
  });

  function toggleItem(list: string[], id: string): string[] {
    return list.includes(id) ? list.filter((x) => x !== id) : [...list, id];
  }

  async function saveBlueprint() {
    saving = true;
    errorMsg = null;
    try {
      const res = await fetch('/api/blueprints', {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({
          name: bpName,
          description: bpDescription,
          author: bpAuthor,
          tags: [
            selectedFamily,
            spec.profile,
            ...(validation?.effectiveWm ? [validation.effectiveWm] : []),
            ...(spec.compute ?? [])
          ],
          isPublic: true,
          spec
        })
      });
      if (!res.ok) {
        const body = await res.json();
        errorMsg = JSON.stringify(body.detail ?? body);
        return;
      }
      const created: BlueprintResponse = await res.json();
      await goto(`/b/${created.shortCode}`);
    } catch (e) {
      errorMsg = String(e);
    } finally {
      saving = false;
    }
  }
</script>

<h1>Multi-Axis Composer</h1>
<p class="muted">
  Target <strong>amd64</strong>, <strong>aarch64</strong>, or <strong>Apple Silicon</strong> as a
  first-class platform, then stack Profile, Window Manager, Compatible Shell &amp; Layout, Visual
  Theme, Compute Stack, and Disk Layout.
</p>

{#if validation}
  <div class="card status-bar" class:invalid={!validation.valid}>
    <div>
      <strong>{validation.valid ? 'Configuration Valid' : 'Validation Errors'}</strong>
      <span class="badge" style="margin-left: 0.5rem;">{validation.platformFamily}</span>
      <span class="badge">{validation.system}</span>
      {#if validation.effectiveWm}
        <span class="badge">
          {validation.effectiveWm} + {validation.effectiveShell} + {validation.effectiveTheme}
        </span>
      {/if}
      {#if !validation.valid}
        <span style="color: var(--red); margin-left: 0.75rem;">{validation.errors.join(' · ')}</span>
      {/if}
    </div>
    <div style="display: flex; gap: 0.5rem; align-items: center;">
      <span class="badge badge-{validation.cachePolicy}">cache: {validation.cachePolicy}</span>
      <button class="btn btn-primary" disabled={!validation.valid || saving} onclick={saveBlueprint}>
        {saving ? 'Saving...' : 'Save & Get Install Code'}
      </button>
    </div>
  </div>
{/if}

{#if errorMsg}
  <p style="color: var(--red)">{errorMsg}</p>
{/if}

{#if catalog}
  <div class="card" style="margin-top: 1rem;">
    <h3>1. Target Platform (amd64 / aarch64 / apple-silicon)</h3>
    <div class="family-grid">
      {#each FAMILY_META as fam}
        <button
          type="button"
          class="family-card"
          class:selected={selectedFamily === fam.id}
          onclick={() => selectPlatformFamily(fam.id)}
        >
          <strong>{fam.label}</strong>
          <span class="muted small">{fam.subtitle}</span>
        </button>
      {/each}
    </div>

    <div class="grid grid-3" style="margin-top: 0.85rem;">
      <label class="field">
        <span>Platform Bootloader Preset</span>
        <select
          bind:value={spec.platform}
          onchange={() => {
            if (selectedPlatform) pruneIncompatibleForSystem(selectedPlatform.system);
            revalidate();
          }}
        >
          {#each familyPlatforms as p}
            <option value={p.id}>{p.name}</option>
          {/each}
        </select>
      </label>

      <label class="field">
        <span>Disk Layout ({targetSystem})</span>
        <select bind:value={spec.diskLayout} onchange={revalidate}>
          {#each compatibleDiskLayouts as dl}
            <option value={dl.id}>{dl.name}</option>
          {/each}
        </select>
      </label>

      <label class="field">
        <span>Machine Profile ({targetSystem})</span>
        <select
          value={spec.machine ?? ''}
          onchange={(e) => {
            const val = (e.currentTarget as HTMLSelectElement).value;
            spec.machine = val === '' ? null : val;
            revalidate();
          }}
        >
          <option value="">Auto-detect on Live ISO</option>
          {#each compatibleMachines as m}
            <option value={m.id}>{m.name}</option>
          {/each}
        </select>
      </label>
    </div>

    {#if selectedPlatform && selectedPlatform.allowAutoInstall === false}
      <div class="callout-warn">
        <strong>Apple Silicon Partition Safety:</strong> Unattended whole-disk auto-partitioning is
        disabled for <code>{selectedPlatform.id}</code> to protect macOS, <code>m1n1</code>, U-Boot,
        and recovery partitions. Generate the flake and install into a prepared Asahi partition.
      </div>
    {/if}
  </div>

  <div class="grid grid-2" style="margin-top: 1rem;">
    <div class="card">
      <h3>2. Blueprint Metadata</h3>
      <label class="field">
        <span>Name</span>
        <input type="text" bind:value={bpName} />
      </label>
      <label class="field">
        <span>Author</span>
        <input type="text" bind:value={bpAuthor} />
      </label>
      <label class="field">
        <span>Description</span>
        <textarea rows="2" bind:value={bpDescription}></textarea>
      </label>
    </div>

    <div class="card">
      <h3>3. Use-Case Profile</h3>
      <div class="stack">
        {#each compatibleProfiles as prof}
          <label class="option-row" class:selected={spec.profile === prof.id}>
            <input
              type="radio"
              name="profile"
              value={prof.id}
              checked={spec.profile === prof.id}
              onchange={() => {
                spec.profile = prof.id;
                if (prof.defaultArt && !spec.tier1ArtId) {
                  const preset = catalog!.art.find((a) => a.id === prof.defaultArt);
                  if (preset) applyArtPreset(preset);
                }
                revalidate();
              }}
            />
            <div>
              <strong>{prof.name}</strong>
              <div class="muted small">{prof.description}</div>
            </div>
          </label>
        {/each}
      </div>
    </div>

    <div class="card" style="grid-column: 1 / -1;">
      <h3>4. Composable Desktop Art Stack (WM &times; Shell/Layout &times; Visual Theme)</h3>
      <p class="muted small" style="margin-top: 0;">
        Start from a curated showcase preset below, or mix any Window Manager, compatible Shell, and
        Visual Theme freely.
      </p>

      <div class="live-compose-preview">
        <div class="live-preview-box">
          {#if matchingCuratedArt?.preview.screenshots?.[0]}
            <img
              src={matchingCuratedArt.preview.screenshots[0]}
              alt="{matchingCuratedArt.name} preview"
              style="width: 100%; height: 100%; object-fit: cover; display: block;"
            />
          {:else}
            <DesktopPreview
              wm={spec.wm ?? 'none'}
              shell={spec.shell ?? 'terminal-tmux-zsh'}
              palette={activeThemeUnit?.palette ?? {}}
              rounding={activeThemeUnit?.rounding ?? 6}
              fontUi={activeThemeUnit?.fonts?.ui ?? 'Noto Sans'}
              fontMono={activeThemeUnit?.fonts?.mono ?? 'JetBrainsMono Nerd Font'}
              label={activeThemeUnit?.name ?? spec.theme ?? 'Custom Stack'}
            />
          {/if}
        </div>
        <div class="live-preview-meta">
          <div class="small muted">ACTIVE STACK PREVIEW</div>
          <div style="font-weight: 700; margin: 0.2rem 0 0.45rem;">
            {spec.wm} &times; {spec.shell} &times; {activeThemeUnit?.name ?? spec.tier1ThemeId ?? spec.theme}
          </div>
          <div class="small muted">
            {matchingCuratedArt
              ? 'Showing curated showcase screenshot. Swap any WM, Shell, or Theme to preview remixes live.'
              : 'Live vector preview reflects your composed WM, Shell geometry, palette, and corner rounding.'}
          </div>
        </div>
      </div>

      <div class="presets-bar">
        <span class="muted small" style="font-weight: 600;">Quick Showcases:</span>
        {#each compatibleShowcases as preset}
          <button
            type="button"
            class="preset-btn"
            class:selected={spec.art === preset.id || spec.tier1ArtId === preset.id}
            onclick={() => {
              applyArtPreset(preset);
              revalidate();
            }}
          >
            {preset.name}
          </button>
        {/each}
      </div>

      <div class="grid grid-3" style="margin-top: 0.9rem;">
        <div>
          <h4 class="layer-head">A. Window Manager ({compatibleWms.length})</h4>
          <div class="stack">
            {#each compatibleWms as w}
              <label class="option-row" class:selected={spec.wm === w.id}>
                <input
                  type="radio"
                  name="wm"
                  checked={spec.wm === w.id}
                  onchange={() => {
                    spec.art = null;
                    spec.tier1ArtId = null;
                    spec.wm = w.id;
                    ensureShellCompatibleWithWm(w.id);
                    revalidate();
                  }}
                />
                <div style="flex: 1;">
                  <div class="row-between">
                    <strong>{w.name}</strong>
                    <span class="badge badge-{w.cachePolicy}">{w.cachePolicy}</span>
                  </div>
                  <div class="muted small">family: <code>{w.family}</code></div>
                </div>
              </label>
            {/each}
          </div>
        </div>

        <div>
          <h4 class="layer-head">B. Compatible Shell ({compatibleShells.length})</h4>
          <div class="stack">
            {#each compatibleShells as sh}
              <label class="option-row" class:selected={spec.shell === sh.id}>
                <input
                  type="radio"
                  name="shell"
                  checked={spec.shell === sh.id}
                  onchange={() => {
                    spec.art = null;
                    spec.tier1ArtId = null;
                    spec.shell = sh.id;
                    revalidate();
                  }}
                />
                <div style="flex: 1;">
                  <div class="row-between">
                    <strong>{sh.name}</strong>
                    <span class="badge">{sh.layout?.panelPosition ?? 'custom'}</span>
                  </div>
                  <div class="muted small">{sh.description}</div>
                </div>
              </label>
            {/each}
          </div>
        </div>

        <div>
          <h4 class="layer-head">C. Visual Theme (Any WM/Shell)</h4>
          <div class="stack">
            {#each allThemes as th}
              {@const isSelected = th.tier === 1 ? spec.tier1ThemeId === th.id : spec.theme === th.id && !spec.tier1ThemeId}
              <label class="option-row" class:selected={isSelected}>
                <input
                  type="radio"
                  name="theme"
                  checked={isSelected}
                  onchange={() => {
                    if (th.tier === 1) {
                      spec.tier1ThemeId = th.id;
                      spec.theme = null;
                    } else {
                      spec.tier1ThemeId = null;
                      spec.theme = th.id;
                    }
                    revalidate();
                  }}
                />
                <div style="flex: 1;">
                  <div class="row-between">
                    <strong>{th.name}</strong>
                    <span class="badge">{th.polarity}{th.tier === 1 ? ' · T1' : ''}</span>
                  </div>
                  <div class="swatches" style="margin-top: 0.35rem;">
                    {#each th.swatches as col}
                      <span class="swatch-mini" style="background: {col}" title={col}></span>
                    {/each}
                  </div>
                </div>
              </label>
            {/each}
          </div>
        </div>
      </div>
    </div>

    <div class="card">
      <h3>5. GPU Compute Stacks ({targetSystem})</h3>
      <div class="stack">
        {#each compatibleCompute as c}
          <label class="option-row" class:selected={spec.compute.includes(c.id)}>
            <input
              type="checkbox"
              checked={spec.compute.includes(c.id)}
              onchange={() => {
                spec.compute = toggleItem(spec.compute, c.id);
                revalidate();
              }}
            />
            <div style="flex: 1;">
              <div class="row-between">
                <strong>{c.name}</strong>
                <span class="badge badge-{c.cachePolicy}">{c.cachePolicy}</span>
              </div>
              <div class="muted small">{c.description}</div>
            </div>
          </label>
        {/each}
      </div>
    </div>

    <div class="card">
      <h3>6. Extra Capability Modules ({targetSystem})</h3>
      <div class="stack">
        {#each compatibleModules as mod}
          {@const fromProfile = validation?.effectiveModules.includes(mod.id) && !spec.modules.includes(mod.id)}
          <label class="option-row" class:selected={spec.modules.includes(mod.id) || fromProfile}>
            <input
              type="checkbox"
              disabled={fromProfile}
              checked={spec.modules.includes(mod.id) || fromProfile}
              onchange={() => {
                spec.modules = toggleItem(spec.modules, mod.id);
                revalidate();
              }}
            />
            <div>
              <strong>{mod.name}</strong>
              <span class="badge" style="margin-left: 0.4rem;">{mod.category}</span>
              {#if fromProfile}<span class="badge">included by profile</span>{/if}
              <div class="muted small">{mod.description}</div>
            </div>
          </label>
        {/each}
      </div>
    </div>
  </div>
{/if}

<style>
  .muted { color: var(--muted); }
  .small { font-size: 0.84rem; }
  .status-bar {
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 1rem;
    flex-wrap: wrap;
    position: sticky;
    top: 4rem;
    z-index: 15;
  }
  .status-bar.invalid {
    border-color: var(--red);
  }
  .family-grid {
    display: grid;
    grid-template-columns: repeat(auto-fit, minmax(210px, 1fr));
    gap: 0.65rem;
  }
  .family-card {
    display: flex;
    flex-direction: column;
    align-items: flex-start;
    gap: 0.2rem;
    padding: 0.75rem 0.9rem;
    border: 1px solid var(--border);
    border-radius: 10px;
    background: #101521;
    color: inherit;
    text-align: left;
    cursor: pointer;
  }
  .family-card.selected {
    border-color: var(--accent);
    background: rgba(56, 189, 248, 0.12);
  }
  .callout-warn {
    margin-top: 0.4rem;
    padding: 0.65rem 0.85rem;
    border-radius: 8px;
    border: 1px solid rgba(250, 204, 21, 0.45);
    background: rgba(250, 204, 21, 0.08);
    font-size: 0.86rem;
  }
  .field {
    display: flex;
    flex-direction: column;
    gap: 0.35rem;
    margin-bottom: 0.85rem;
    font-size: 0.9rem;
    font-weight: 600;
  }
  .stack {
    display: flex;
    flex-direction: column;
    gap: 0.55rem;
  }
  .presets-bar {
    display: flex;
    flex-wrap: wrap;
    gap: 0.45rem;
    align-items: center;
  }
  .live-compose-preview {
    display: grid;
    grid-template-columns: minmax(240px, 340px) 1fr;
    gap: 1rem;
    align-items: center;
    padding: 0.75rem;
    margin-bottom: 0.85rem;
    border: 1px solid var(--border);
    border-radius: 10px;
    background: #0d111a;
  }
  @media (max-width: 720px) {
    .live-compose-preview {
      grid-template-columns: 1fr;
    }
  }
  .live-preview-box {
    aspect-ratio: 16 / 9;
    border: 1px solid var(--border);
    border-radius: 8px;
    overflow: hidden;
    background: #090c12;
  }
  .preset-btn {
    padding: 0.3rem 0.65rem;
    border-radius: 999px;
    border: 1px solid var(--border);
    background: #101521;
    color: inherit;
    font-size: 0.82rem;
    cursor: pointer;
  }
  .preset-btn.selected {
    border-color: var(--accent);
    background: rgba(56, 189, 248, 0.15);
  }
  .layer-head {
    margin: 0 0 0.5rem;
    font-size: 0.92rem;
    color: var(--accent);
  }
  .swatch-mini {
    display: inline-block;
    width: 14px;
    height: 14px;
    border-radius: 4px;
    border: 1px solid rgba(255, 255, 255, 0.2);
  }
  .option-row {
    display: flex;
    align-items: flex-start;
    gap: 0.65rem;
    padding: 0.6rem;
    border: 1px solid var(--border);
    border-radius: 8px;
    cursor: pointer;
    background: #101521;
  }
  .option-row.selected {
    border-color: var(--accent);
    background: rgba(56, 189, 248, 0.08);
  }
  .row-between {
    display: flex;
    justify-content: space-between;
    align-items: center;
    gap: 0.5rem;
  }
</style>
