<script lang="ts">
  import { onMount } from 'svelte';
  import type { Catalog } from '$lib/types';

  let catalog = $state<Catalog | null>(null);

  onMount(async () => {
    const res = await fetch('/api/catalog');
    if (res.ok) catalog = await res.json();
  });
</script>

<h1>Redistributable Hardware Quirks & Machines</h1>
<p class="muted">
  Every hardware quirk and machine profile in Ournix carries declarative PCI/USB/DMI match rules
  and exports as an independent NixOS module you can import into any flake.
</p>

{#if catalog}
  <section style="margin-top: 1.5rem;">
    <h2>Multi-Arch Platforms ({catalog.platforms.length})</h2>
    <div class="grid grid-3">
      {#each catalog.platforms as p}
        <div class="card">
          <div class="row-between">
            <strong>{p.name}</strong>
            <span class="badge">{p.family}</span>
          </div>
          <p class="muted small">{p.description}</p>
          <div class="meta-tags">
            <span class="badge">{p.system}</span>
            <span class="badge">bootloader: {p.bootloader}</span>
            {#if p.allowAutoInstall === false}
              <span class="badge badge-homelab-cache">manual partition</span>
            {/if}
          </div>
          <pre class="codebox">imports = [ inputs.ournix.nixosModules.platforms.{p.id} ];</pre>
        </div>
      {/each}
    </div>
  </section>

  <section style="margin-top: 2rem;">
    <h2>Device-Class Quirks ({catalog.quirks.length})</h2>
    <div class="grid grid-2">
      {#each catalog.quirks as q}
        <div class="card">
          <div class="row-between">
            <strong>{q.name}</strong>
            <span class="badge">{q.safety}</span>
          </div>
          <p class="muted small">{q.description}</p>
          <p class="small"><strong>Why:</strong> <span class="muted">{q.rationale}</span></p>
          <div class="meta-tags">
            {#each q.platforms ?? [] as plat}<span class="badge">{plat}</span>{/each}
            {#if q.match.pciIds.length}<span class="badge">PCI: {q.match.pciIds.join(', ')}</span>{/if}
            {#if q.match.pciVendor}<span class="badge">Vendor: {q.match.pciVendor}</span>{/if}
            {#if q.match.usbIds.length}<span class="badge">USB: {q.match.usbIds.join(', ')}</span>{/if}
            {#if q.match.cpuModelRegex}<span class="badge">CPU: /{q.match.cpuModelRegex}/</span>{/if}
            {#if q.match.deviceTreePrefix}<span class="badge">DT: {q.match.deviceTreePrefix}*</span>{/if}
            {#if q.match.dmiVendor}<span class="badge">DMI: {q.match.dmiVendor}</span>{/if}
          </div>
          <pre class="codebox">imports = [ inputs.ournix.nixosModules.quirks.{q.id} ];</pre>
        </div>
      {/each}
    </div>
  </section>

  <section style="margin-top: 2rem;">
    <h2>Verified Machine Profiles ({catalog.machines.length})</h2>
    <div class="grid grid-2">
      {#each catalog.machines as m}
        <div class="card">
          <div class="row-between">
            <strong>{m.name}</strong>
            <span class="badge">{m.isGeneric ? 'fallback' : 'hardware-matched'}</span>
          </div>
          <p class="muted small">{m.description}</p>
          <div class="meta-tags">
            {#each m.platforms ?? [] as plat}<span class="badge">{plat}</span>{/each}
            {#if m.match.dmi.sysVendor}<span class="badge">Vendor: {m.match.dmi.sysVendor}</span>{/if}
            {#if m.match.dmi.productNamePattern}<span class="badge">Product: {m.match.dmi.productNamePattern}</span>{/if}
            {#if m.match.deviceTreePrefix}<span class="badge">DT: {m.match.deviceTreePrefix}*</span>{/if}
            {#each m.quirks as q}<span class="badge badge-homelab-cache">+{q}</span>{/each}
          </div>
          <pre class="codebox">imports = [ inputs.ournix.nixosModules.machines.{m.id} ];</pre>
        </div>
      {/each}
    </div>
  </section>
{/if}

<style>
  .muted { color: var(--muted); }
  .small { font-size: 0.86rem; }
  .row-between { display: flex; justify-content: space-between; align-items: center; gap: 0.5rem; }
  .meta-tags { display: flex; flex-wrap: wrap; gap: 0.35rem; margin: 0.5rem 0; }
</style>
