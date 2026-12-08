<script lang="ts">
  import '../app.css';
  import { page } from '$app/stores';

  let { children } = $props();

  const links = [
    { href: '/', label: 'Home' },
    { href: '/compose', label: 'Compose' },
    { href: '/art', label: 'Desktop Art' },
    { href: '/hardware', label: 'Hardware & Quirks' },
    { href: '/download', label: 'Download ISO' }
  ];
</script>

<header class="navbar">
  <div class="container nav-inner">
    <a class="brand" href="/">
      <span class="brand-mark">OX</span>
      <span>Ournix</span>
    </a>
    <nav class="nav-links">
      {#each links as link}
        <a
          href={link.href}
          class:active={$page.url.pathname === link.href}
        >
          {link.label}
        </a>
      {/each}
    </nav>
  </div>
</header>

<main class="container">
  {@render children()}
</main>

<style>
  .navbar {
    background: rgba(18, 23, 34, 0.9);
    border-bottom: 1px solid var(--border);
    position: sticky;
    top: 0;
    z-index: 20;
    backdrop-filter: blur(8px);
  }
  .nav-inner {
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding-top: 0.85rem;
    padding-bottom: 0.85rem;
    gap: 1rem;
    flex-wrap: wrap;
  }
  .brand {
    display: flex;
    align-items: center;
    gap: 0.6rem;
    font-weight: 800;
    font-size: 1.15rem;
    color: var(--text);
  }
  .brand:hover {
    text-decoration: none;
  }
  .brand-mark {
    background: linear-gradient(135deg, #38bdf8, #6366f1);
    color: #fff;
    font-family: var(--mono);
    font-size: 0.82rem;
    padding: 0.25rem 0.45rem;
    border-radius: 6px;
  }
  .nav-links {
    display: flex;
    gap: 1.25rem;
    flex-wrap: wrap;
  }
  .nav-links a {
    color: var(--muted);
    font-weight: 600;
    font-size: 0.92rem;
  }
  .nav-links a.active,
  .nav-links a:hover {
    color: var(--text);
    text-decoration: none;
  }
</style>
