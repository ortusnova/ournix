<script lang="ts">
  import { onMount } from 'svelte';
  import type { IsoEntry } from '$lib/types';

  let isos = $state<IsoEntry[]>([]);
  let cacheInfo = $state<{ cacheUrl: string; publicKey: string } | null>(null);

  onMount(async () => {
    const [isoRes, cacheRes] = await Promise.all([
      fetch('/api/isos'),
      fetch('/api/cache-info')
    ]);
    if (isoRes.ok) isos = await isoRes.json();
    if (cacheRes.ok) cacheInfo = await cacheRes.json();
  });

  function formatSize(bytes: number): string {
    return `${(bytes / (1024 * 1024)).toFixed(1)} MiB`;
  }
  const cacheSnippet = $derived(
    cacheInfo
      ? `nix.settings = {\n  extra-substituters = [ "${cacheInfo.cacheUrl}" ];\n  extra-trusted-public-keys = [ "${cacheInfo.publicKey || 'ournix-cache-1:...'}" ];\n};`
      : ''
  );
</script>

<h1>Download Ournix Generic Live ISO</h1>
<p class="muted">
  One minimal live installer ISO boots on arbitrary hardware, runs the Rust hardware scanner &
  wizard, and pulls your exact chosen Blueprint closure from our binary cache.
</p>

<section style="margin-top: 1.25rem;">
  <h2>Available ISOs</h2>
  {#if isos.length === 0}
    <div class="card muted">
      No built ISOs found in <code>OURNIX_ISO_DIR</code> yet. Build one with
      <code>nix build .#generic-iso</code>.
    </div>
  {:else}
    <div class="grid grid-2">
      {#each isos as iso}
        <div class="card">
          <strong>{iso.filename}</strong>
          <p class="muted small">{formatSize(iso.sizeBytes)} · SHA256: <code>{iso.sha256.slice(0, 16)}...</code></p>
          <a class="btn btn-primary" href={iso.downloadUrl}>Download ISO</a>
        </div>
      {/each}
    </div>
  {/if}
</section>

{#if cacheInfo}
  <section style="margin-top: 1.75rem;">
    <div class="card">
      <h3>Homelab Binary Cache Configuration</h3>
      <p class="muted small">
        The Generic ISO configures this cache automatically. Existing NixOS users can add it to
        <code>nix.settings</code>:
      </p>
      <pre class="codebox">{cacheSnippet}</pre>
    </div>
  </section>
{/if}

<style>
  .muted { color: var(--muted); }
  .small { font-size: 0.85rem; }
</style>
