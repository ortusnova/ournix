<script lang="ts">
  import type { BlueprintResponse } from '$lib/types';

  let { data }: { data: { blueprint: BlueprintResponse } } = $props();
  const bp = $derived(data.blueprint);

  const installCmd = $derived(
    bp.validation.allowAutoInstall
      ? `sudo ournix install --blueprint ${bp.shortCode} --yes`
      : `ournix generate --blueprint ${bp.shortCode} --output /mnt/etc/nixos`
  );

  function copyCmd() {
    navigator.clipboard?.writeText(installCmd);
  }
</script>

<div class="card hero-bp">
  <div class="row-between">
    <div>
      <span class="badge">{bp.validation.platformFamily}</span>
      <span class="badge">{bp.validation.system}</span>
      <span class="badge badge-{bp.validation.cachePolicy}">{bp.validation.cachePolicy}</span>
      <h1 style="margin: 0.45rem 0 0.25rem;">{bp.name}</h1>
      <p class="muted">{bp.description || 'Shared Ournix Blueprint'} · by {bp.author}</p>
    </div>
    <div class="code-display">
      <div class="muted small">INSTALL CODE</div>
      <div class="big-code">{bp.shortCode}</div>
    </div>
  </div>

  <div class="install-box">
    <pre class="codebox" style="margin: 0; flex: 1;">{installCmd}</pre>
    <button class="btn" onclick={copyCmd}>Copy Command</button>
    <a class="btn btn-primary" href="/compose?fork={bp.shortCode}">Remix in Composer</a>
    <a class="btn" href="/api/blueprints/{bp.shortCode}/flake.nix" download="{bp.shortCode}-flake.nix">Download flake.nix</a>
  </div>
  {#if !bp.validation.allowAutoInstall}
    <p class="muted small" style="margin-top: 0.65rem;">
      Note: <code>{bp.spec.platform}</code> disables destructive auto-partitioning to preserve macOS / Asahi
      <code>m1n1</code> &amp; U-Boot partitions. Generate the flake and install into your prepared partition.
    </p>
  {/if}
</div>

<div class="grid grid-2" style="margin-top: 1.25rem;">
  <div class="card">
    <h3>Resolved Axes</h3>
    <ul class="axis-list">
      <li><strong>Platform:</strong> <code>{bp.spec.platform}</code> ({bp.validation.platformFamily} · <code>{bp.validation.system}</code>)</li>
      <li><strong>Profile:</strong> <code>{bp.spec.profile}</code></li>
      <li><strong>Window Manager:</strong> <code>{bp.validation.effectiveWm ?? bp.spec.wm ?? 'none'}</code></li>
      <li><strong>Shell &amp; Layout:</strong> <code>{bp.validation.effectiveShell ?? bp.spec.shell ?? 'terminal-tmux-zsh'}</code></li>
      <li><strong>Visual Theme:</strong> <code>{bp.validation.effectiveTheme ?? bp.spec.tier1ThemeId ?? bp.spec.theme ?? 'midnight-breeze'}</code></li>
      <li><strong>Art Showcase:</strong> <code>{bp.spec.tier1ArtId ?? bp.spec.art ?? 'custom mix'}</code></li>
      <li><strong>Machine:</strong> <code>{bp.spec.machine ?? 'auto-detect on live ISO'}</code></li>
      <li><strong>Disk Layout:</strong> <code>{bp.spec.diskLayout}</code></li>
      <li><strong>Compute:</strong> <code>{bp.spec.compute.join(', ') || 'none'}</code></li>
      <li><strong>Effective Modules:</strong> <code>{bp.validation.effectiveModules.join(', ')}</code></li>
    </ul>
  </div>

  <div class="card">
    <h3>Generated <code>flake.nix</code></h3>
    <pre class="codebox">{bp.flakeNix}</pre>
  </div>
</div>

<style>
  .muted { color: var(--muted); }
  .small { font-size: 0.76rem; }
  .row-between { display: flex; justify-content: space-between; align-items: center; gap: 1rem; flex-wrap: wrap; }
  .code-display {
    text-align: center;
    background: #090c12;
    border: 1px solid var(--accent);
    border-radius: 10px;
    padding: 0.65rem 1.25rem;
  }
  .big-code {
    font-family: var(--mono);
    font-size: 1.8rem;
    font-weight: 800;
    letter-spacing: 0.12em;
    color: var(--accent);
  }
  .install-box {
    display: flex;
    gap: 0.65rem;
    align-items: center;
    flex-wrap: wrap;
    margin-top: 1rem;
  }
  .axis-list {
    list-style: none;
    padding: 0;
    margin: 0;
    display: flex;
    flex-direction: column;
    gap: 0.45rem;
  }
</style>
