<script lang="ts">
  import type { ThemePalette } from '$lib/types';

  interface Props {
    wm?: string;
    shell?: string;
    palette?: Partial<ThemePalette>;
    rounding?: number;
    fontUi?: string;
    fontMono?: string;
    label?: string;
  }

  let {
    wm = 'kwin',
    shell = 'plasma-minimal',
    palette = {},
    rounding = 6,
    fontUi = 'Noto Sans',
    fontMono = 'JetBrainsMono Nerd Font',
    label = ''
  }: Props = $props();

  const p = $derived({
    bg: palette.bg ?? '#1b1e20',
    surface: palette.surface ?? '#232629',
    fg: palette.fg ?? '#fcfcfc',
    muted: palette.muted ?? '#9aa5b1',
    accent: palette.accent ?? '#3daee9',
    accent2: palette.accent2 ?? '#2980b9',
    success: palette.success ?? '#2ecc71',
    warning: palette.warning ?? '#f1c40f',
    urgent: palette.urgent ?? '#e74c3c'
  });

  const rx = $derived(Math.max(0, Math.min(16, rounding ?? 6)));
</script>

<svg
  viewBox="0 0 640 360"
  class="desktop-preview-svg"
  role="img"
  aria-label={label || `${wm} + ${shell} desktop preview`}
>
  <rect width="640" height="360" fill={p.bg} />

  {#if shell === 'terminal-tmux-zsh'}
    <!-- Left Neovim pane -->
    <rect x="10" y="10" width="302" height="314" fill={p.bg} stroke={p.accent} stroke-width="2" />
    <text x="20" y="28" fill={p.accent} font-family={fontMono} font-size="10" font-weight="700">
      NVIM · flake.nix
    </text>
    <text x="20" y="50" fill={p.muted} font-family={fontMono} font-size="9">1  ournix.lib.mkSystem</text>
    <text x="20" y="66" fill={p.fg} font-family={fontMono} font-size="9">2    wm = "{wm}"</text>
    <text x="20" y="82" fill={p.success} font-family={fontMono} font-size="9">3    shell = "{shell}"</text>
    <rect x="11" y="304" width="300" height="19" fill={p.surface} />
    <text x="18" y="317" fill={p.success} font-family={fontMono} font-size="8" font-weight="700">
      NORMAL · flake.nix
    </text>

    <!-- Right stacked panes -->
    <rect x="320" y="10" width="310" height="154" fill={p.bg} stroke={p.muted} stroke-width="1" />
    <rect x="330" y="22" width="66" height="14" rx="2" fill={p.accent} />
    <text x="336" y="32" fill={p.bg} font-family={fontMono} font-size="8" font-weight="700">ournix</text>
    <rect x="400" y="22" width="72" height="14" rx="2" fill={p.accent2} />
    <text x="406" y="32" fill={p.bg} font-family={fontMono} font-size="8" font-weight="700">~/nixos</text>
    <text x="330" y="56" fill={p.success} font-family={fontMono} font-size="9">$ ournix scan</text>
    <text x="330" y="74" fill={p.fg} font-family={fontMono} font-size="8">
      Bullet-Train Zsh · Neovim · Tmux
    </text>

    <rect x="320" y="172" width="310" height="152" fill={p.bg} stroke={p.muted} stroke-width="1" />
    <text x="330" y="194" fill={p.warning} font-family={fontMono} font-size="9">$ eza -la catalog/</text>
    <text x="330" y="214" fill={p.accent2} font-family={fontMono} font-size="8">wms/  shells/  themes/  art/</text>

    <!-- Tmux bottom bar -->
    <rect x="0" y="336" width="640" height="24" fill={p.surface} />
    <rect x="0" y="336" width="68" height="24" fill={p.accent} />
    <text x="10" y="352" fill={p.bg} font-family={fontMono} font-size="9" font-weight="700">ournix</text>
    <text x="80" y="352" fill={p.fg} font-family={fontMono} font-size="9">0:zsh*  1:services</text>
    <text x="530" y="352" fill={p.success} font-family={fontMono} font-size="9">{label || wm}</text>
  {:else if shell === 'plasma-top-3col'}
    <!-- Top Plasma panel -->
    <rect x="0" y="0" width="640" height="26" fill={p.surface} />
    <rect x="0" y="25" width="640" height="1" fill={p.accent} opacity="0.7" />
    <circle cx="15" cy="13" r="6" fill={p.accent} />
    <rect x="28" y="5" width="24" height="16" rx="2" fill={p.bg} stroke={p.muted} stroke-width="0.6" />
    <rect x="30" y="7" width="9" height="5" fill={p.accent} />
    <rect x="58" y="6" width="84" height="14" rx="2" fill={p.accent} opacity="0.25" />
    <text x="546" y="16" fill={p.fg} font-family={fontUi} font-size="8" font-weight="600">
      {label || '3:42 PM'}
    </text>

    <!-- 3-Column horizontal tiles (0.25 | 0.50 | 0.25) -->
    <rect x="8" y="34" width="150" height="318" rx={rx} fill={p.surface} stroke={p.muted} stroke-width="1" />
    <rect x="8" y="34" width="150" height="20" rx={rx} fill={p.bg} opacity="0.6" />
    <text x="16" y="47" fill={p.fg} font-family={fontUi} font-size="8" font-weight="700">Dolphin</text>
    <rect x="16" y="64" width="134" height="16" rx="3" fill={p.accent} opacity="0.22" />
    <rect x="16" y="88" width="96" height="8" rx="2" fill={p.muted} opacity="0.5" />
    <rect x="16" y="104" width="118" height="8" rx="2" fill={p.muted} opacity="0.35" />

    <rect x="166" y="34" width="308" height="318" rx={rx} fill={p.bg} stroke={p.accent} stroke-width="2" />
    <rect x="166" y="34" width="308" height="20" rx={rx} fill={p.surface} />
    <text x="176" y="47" fill={p.fg} font-family={fontUi} font-size="8" font-weight="700">
      Konsole — zsh (3-col center)
    </text>
    <rect x="178" y="66" width="54" height="13" rx="2" fill={p.accent} />
    <rect x="236" y="66" width="76" height="13" rx="2" fill={p.success} />
    <text x="178" y="96" fill={p.fg} font-family={fontMono} font-size="9">
      $ nixos-rebuild switch --flake .#
    </text>
    <text x="178" y="114" fill={p.accent2} font-family={fontMono} font-size="8">
      wm: {wm} · shell: {shell}
    </text>

    <rect x="482" y="34" width="150" height="318" rx={rx} fill={p.surface} stroke={p.muted} stroke-width="1" />
    <rect x="482" y="34" width="150" height="20" rx={rx} fill={p.bg} opacity="0.6" />
    <text x="490" y="47" fill={p.fg} font-family={fontUi} font-size="8" font-weight="700">Firefox</text>
    <rect x="492" y="64" width="130" height="14" rx="7" fill={p.bg} />
    <rect x="492" y="88" width="130" height="58" rx={rx} fill={p.bg} opacity="0.6" stroke={p.accent2} stroke-width="1" />
    <circle cx="506" cy="110" r="6" fill={p.accent} />
    <circle cx="524" cy="110" r="6" fill={p.accent2} />
    <circle cx="542" cy="110" r="6" fill={p.success} />
  {:else if shell === 'waybar-fuzzel-mako'}
    <!-- Top Waybar -->
    <rect x="0" y="0" width="640" height="24" fill={p.surface} />
    <rect x="0" y="23" width="640" height="1.5" fill={p.accent} />
    <rect x="8" y="4" width="78" height="16" rx={Math.min(rx, 8)} fill={p.bg} />
    <text x="16" y="15" fill={p.fg} font-family={fontUi} font-size="8" font-weight="600">Dec 9 15:42</text>
    <text x="275" y="15" fill={p.accent} font-family={fontUi} font-size="8" font-weight="700">
      {wm} · waybar
    </text>
    <rect x="530" y="4" width="46" height="16" rx={Math.min(rx, 8)} fill={p.bg} />
    <text x="538" y="15" fill={p.success} font-family={fontUi} font-size="7.5">WIFI</text>
    <rect x="582" y="4" width="50" height="16" rx={Math.min(rx, 8)} fill={p.bg} />
    <text x="590" y="15" fill={p.fg} font-family={fontUi} font-size="7.5">BAT</text>

    {#if wm === 'niri'}
      <!-- Niri scrollable columns -->
      <rect x="10" y="34" width="376" height="314" rx={rx} fill={p.surface} stroke={p.accent} stroke-width="2.5" />
      <text x="22" y="54" fill={p.accent} font-family={fontMono} font-size="9" font-weight="700">
        Alacritty — scrollable col 1
      </text>
      <text x="22" y="76" fill={p.fg} font-family={fontMono} font-size="8.5">
        $ ournix generate --blueprint remix
      </text>
      <rect x="396" y="34" width="234" height="314" rx={rx} fill={p.surface} stroke={p.muted} stroke-width="1" />
      <text x="410" y="54" fill={p.fg} font-family={fontUi} font-size="9" font-weight="600">
        Firefox — col 2
      </text>

      <!-- Fuzzel launcher -->
      <rect x="205" y="102" width="230" height="136" rx={rx} fill={p.bg} stroke={p.accent2} stroke-width="2" />
      <rect x="215" y="112" width="210" height="22" rx="4" fill={p.surface} />
      <text x="224" y="126" fill={p.accent} font-family={fontUi} font-size="9" font-weight="700">&gt; fuzzel</text>
      <text x="224" y="154" fill={p.fg} font-family={fontUi} font-size="8.5">Alacritty</text>
      <text x="224" y="172" fill={p.muted} font-family={fontUi} font-size="8.5">Firefox</text>

      <!-- Mako toast -->
      <rect x="466" y="40" width="160" height="40" rx={rx} fill={p.bg} stroke={p.accent} stroke-width="1.5" />
      <text x="476" y="56" fill={p.fg} font-family={fontUi} font-size="8" font-weight="700">Mako notification</text>
      <text x="476" y="70" fill={p.success} font-family={fontUi} font-size="7.5">{label || 'Wayland ready'}</text>
    {:else}
      <!-- Hyprland master + stack tiles -->
      <rect x="10" y="34" width="330" height="314" rx={rx} fill={p.surface} stroke={p.accent} stroke-width="2.5" />
      <text x="22" y="54" fill={p.accent2} font-family={fontMono} font-size="9" font-weight="700">
        Alacritty — {wm}
      </text>
      <text x="22" y="76" fill={p.fg} font-family={fontMono} font-size="8.5">
        rounding = {rx}px
      </text>
      <rect x="350" y="34" width="280" height="152" rx={rx} fill={p.surface} stroke={p.accent2} stroke-width="1.5" />
      <text x="364" y="54" fill={p.accent} font-family={fontMono} font-size="8.5" font-weight="700">btop</text>
      <polyline points="366,142 410,120 455,128 500,98 550,112 608,88" fill="none" stroke={p.success} stroke-width="2" />
      <rect x="350" y="196" width="280" height="152" rx={rx} fill={p.surface} stroke={p.muted} stroke-width="1" />
      <text x="364" y="216" fill={p.fg} font-family={fontUi} font-size="8.5" font-weight="600">Mako + Fuzzel</text>
    {/if}
  {:else}
    <!-- plasma-minimal / stock Plasma 6 bottom panel -->
    <rect x="40" y="28" width="320" height="225" rx={rx} fill={p.surface} stroke={p.muted} stroke-width="1" />
    <rect x="40" y="28" width="320" height="22" rx={rx} fill={p.bg} opacity="0.55" />
    <text x="52" y="43" fill={p.fg} font-family={fontUi} font-size="8.5" font-weight="600">Kate — NixOS</text>
    <text x="54" y="72" fill={p.accent} font-family={fontMono} font-size="8.5">theme = "{label || 'custom'}"</text>

    <rect x="240" y="84" width="360" height="224" rx={rx} fill={p.bg} stroke={p.accent} stroke-width="2" />
    <rect x="240" y="84" width="360" height="22" rx={rx} fill={p.surface} />
    <text x="252" y="99" fill={p.fg} font-family={fontUi} font-size="8.5" font-weight="700">
      Konsole — {wm}
    </text>
    <text x="254" y="128" fill={p.accent} font-family={fontMono} font-size="9">$ ournix scan</text>
    <text x="254" y="146" fill={p.success} font-family={fontMono} font-size="8">
      shell: {shell} · rounding: {rx}px
    </text>

    <rect x="0" y="332" width="640" height="28" fill={p.surface} />
    <rect x="0" y="332" width="640" height="1" fill={p.accent} opacity="0.5" />
    <circle cx="16" cy="346" r="6.5" fill={p.accent} />
    <rect x="32" y="338" width="88" height="16" rx="3" fill={p.bg} stroke={p.accent} stroke-width="1" />
    <text x="580" y="350" fill={p.fg} font-family={fontUi} font-size="8.5" font-weight="600">15:42</text>
  {/if}
</svg>

<style>
  .desktop-preview-svg {
    width: 100%;
    height: auto;
    display: block;
    border-radius: 8px;
  }
</style>
