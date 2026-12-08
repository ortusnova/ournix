<script lang="ts">
  import { onMount } from 'svelte';
  import { goto } from '$app/navigation';
  import { page } from '$app/stores';
  import type { BlueprintResponse, BlueprintSpec, Catalog, ValidationResponse } from '$lib/types';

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
    modules: [],
    diskLayout: 'single-disk-btrfs'
  });

  let validation = $state<ValidationResponse | null>(null);
  let saving = $state(false);
  let errorMsg = $state<string | null>(null);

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
    const forkParam = $page.url.searchParams.get('fork');

    if (forkParam) {
      const forkRes = await fetch(`/api/blueprints/${forkParam}`);
      if (forkRes.ok) {
        const src: BlueprintResponse = await forkRes.json();
        bpName = `${src.name} (Remix)`;
        bpDescription = src.description;
        spec = { ...src.spec };
      }
    } else if (tier1Param) {
      spec.art = null;
      spec.tier1ArtId = tier1Param;
    } else if (artParam) {
      spec.art = artParam;
      spec.tier1ArtId = null;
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
          tags: [spec.profile, ...(spec.compute ?? [])],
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
  Combine an architectural Profile, Desktop Art Pack, Capability Modules, Compute Stack, and Disk
  Layout. Hardware quirks are auto-detected at boot on the Live ISO (or pre-selected here).
</p>

{#if validation}
  <div class="card status-bar" class:invalid={!validation.valid}>
    <div>
      <strong>{validation.valid ? 'Configuration Valid' : 'Validation Errors'}</strong>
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
  <div class="grid grid-2" style="margin-top: 1rem;">
    <div class="card">
      <h3>1. Blueprint Metadata</h3>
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
      <h3>2. Use-Case Profile</h3>
      <div class="stack">
        {#each catalog.profiles as prof}
          <label class="option-row" class:selected={spec.profile === prof.id}>
            <input
              type="radio"
              name="profile"
              value={prof.id}
              checked={spec.profile === prof.id}
              onchange={() => {
                spec.profile = prof.id;
                if (prof.defaultArt && !spec.tier1ArtId) spec.art = prof.defaultArt;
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

    <div class="card">
      <h3>3. Desktop Art Pack (DE + Apps + Theme)</h3>
      <div class="stack">
        {#each catalog.art as art}
          <label class="option-row" class:selected={spec.art === art.id && !spec.tier1ArtId}>
            <input
              type="radio"
              name="art"
              checked={spec.art === art.id && !spec.tier1ArtId}
              onchange={() => {
                spec.art = art.id;
                spec.tier1ArtId = null;
                revalidate();
              }}
            />
            <div style="flex: 1;">
              <div class="row-between">
                <strong>{art.name}</strong>
                <span class="badge badge-{art.cachePolicy}">{art.cachePolicy}</span>
              </div>
              <div class="muted small">{art.desktop} · {art.preview.apps.slice(0, 4).join(', ')}</div>
            </div>
          </label>
        {/each}

        {#each catalog.communityArt ?? [] as cart}
          <label class="option-row" class:selected={spec.tier1ArtId === cart.id}>
            <input
              type="radio"
              name="art"
              checked={spec.tier1ArtId === cart.id}
              onchange={() => {
                spec.art = null;
                spec.tier1ArtId = cart.id;
                revalidate();
              }}
            />
            <div style="flex: 1;">
              <div class="row-between">
                <strong>{cart.name} (Community)</strong>
                <span class="badge badge-nixos-cache">Tier-1</span>
              </div>
              <div class="muted small">by {cart.author} · {cart.desktop}</div>
            </div>
          </label>
        {/each}
      </div>
    </div>

    <div class="card">
      <h3>4. GPU Compute Stacks</h3>
      <div class="stack">
        {#each catalog.compute as c}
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
      <h3>5. Extra Capability Modules</h3>
      <div class="stack">
        {#each catalog.modules as mod}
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

    <div class="card">
      <h3>6. Platform, Machine & Disk Layout</h3>
      <label class="field">
        <span>Platform Bootloader</span>
        <select bind:value={spec.platform} onchange={revalidate}>
          {#each catalog.platforms as p}
            <option value={p.id}>{p.name}</option>
          {/each}
        </select>
      </label>

      <label class="field">
        <span>Disk Layout</span>
        <select bind:value={spec.diskLayout} onchange={revalidate}>
          {#each catalog.diskLayouts as dl}
            <option value={dl.id}>{dl.name}</option>
          {/each}
        </select>
      </label>

      <label class="field">
        <span>Machine Profile (leave Auto for Live ISO hardware detection)</span>
        <select
          value={spec.machine ?? ''}
          onchange={(e) => {
            const val = (e.currentTarget as HTMLSelectElement).value;
            spec.machine = val === '' ? null : val;
            revalidate();
          }}
        >
          <option value="">Auto-detect on Live ISO</option>
          {#each catalog.machines as m}
            <option value={m.id}>{m.name}</option>
          {/each}
        </select>
      </label>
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
