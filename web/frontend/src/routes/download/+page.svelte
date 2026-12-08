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

<h1>Download Ournix Generic Live ISOs</h1>
<p class="muted">
  Minimal multi-arch live installer ISOs for <strong>amd64</strong> (<code>x86_64-linux</code>) and
  <strong>aarch64</strong> (<code>aarch64-linux</code>) run the Rust hardware scanner &amp; wizard
  and pull your exact Blueprint closure from the binary cache. On <strong>Apple Silicon</strong>,
  prepare the Asahi <code>m1n1</code> + U-Boot partition first and install via the generated flake.
</p>

<section style="margin-top: 1.25rem;">
  <h2>Available ISOs</h2>
  {#if isos.length === 0}
    <div class="card muted">
      No built ISOs found in <code>OURNIX_ISO_DIR</code> yet. Build per-platform ISOs with:
      <pre class="codebox" style="margin-top: 0.65rem;">nix build .#packages.x86_64-linux.generic-iso
nix build .#packages.aarch64-linux.generic-iso</pre>
    </div>
  {:else}
    <div class="grid grid-2">
      {#each isos as iso}
        <div class="card">
          <div style="display: flex; justify-content: space-between; align-items: center; gap: 0.5rem;">
            <strong>{iso.filename}</strong>
            {#if iso.platformFamily}
              <span class="badge">{iso.platformFamily}</span>
            {/if}
          </div>
          <p class="muted small">
            {iso.arch ? `${iso.arch} · ` : ''}{formatSize(iso.sizeBytes)} · SHA256:
            <code>{iso.sha256.slice(0, 16)}...</code>
          </p>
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
