export type CachePolicy = 'nixos-cache' | 'homelab-cache' | 'local-build';

export interface QuirkUnit {
  id: string;
  name: string;
  description: string;
  author: string;
  tags: string[];
  cachePolicy: CachePolicy;
  safety: string;
  rationale: string;
  match: {
    pciIds: string[];
    pciVendor: string | null;
    usbIds: string[];
    cpuModelRegex: string | null;
    chassisTypes: number[];
  };
}

export interface MachineUnit {
  id: string;
  name: string;
  description: string;
  tags: string[];
  cachePolicy: CachePolicy;
  isGeneric: boolean;
  quirks: string[];
  recommendedCompute: string[];
  match: {
    dmi: {
      sysVendor: string | null;
      productNamePattern: string | null;
      boardNamePattern: string | null;
      chassisTypes: number[];
    };
  };
}

export interface PlatformUnit {
  id: string;
  name: string;
  description: string;
  bootloader: string;
  cachePolicy: CachePolicy;
}

export interface ComputeUnit {
  id: string;
  name: string;
  description: string;
  vendor: string;
  api: string;
  cachePolicy: CachePolicy;
  conflicts: string[];
}

export interface ModuleUnit {
  id: string;
  name: string;
  description: string;
  category: string;
  cachePolicy: CachePolicy;
  requires: string[];
  conflicts: string[];
}

export interface ProfileUnit {
  id: string;
  name: string;
  description: string;
  cachePolicy: CachePolicy;
  modules: string[];
  defaultArt: string | null;
  ssh: { enable: boolean; openFirewall: boolean };
}

export interface ArtUnit {
  id: string;
  name: string;
  description: string;
  author: string;
  desktop: string;
  cachePolicy: CachePolicy;
  tier?: number;
  likesCount?: number;
  preview: {
    summary: string;
    palette: string[];
    fonts: string[];
    apps: string[];
  };
}

export interface DiskLayoutUnit {
  id: string;
  name: string;
  description: string;
  mode: string;
  bootloaders: string[];
  roles: { name: string; descriptor: string }[];
  cachePolicy: CachePolicy;
}

export interface Tier1Allowlist {
  desktops: string[];
  colorSchemes: string[];
  themes: string[];
  iconThemes: string[];
  fonts: string[];
  apps: string[];
  konsoleColorSchemes: string[];
  shells: string[];
}

export interface Catalog {
  version: number;
  name: string;
  quirks: QuirkUnit[];
  machines: MachineUnit[];
  platforms: PlatformUnit[];
  compute: ComputeUnit[];
  modules: ModuleUnit[];
  profiles: ProfileUnit[];
  art: ArtUnit[];
  communityArt?: ArtUnit[];
  diskLayouts: DiskLayoutUnit[];
  tier1Allowlist: Tier1Allowlist;
}

export interface BlueprintSpec {
  platform: string;
  machine: string | null;
  quirks: string[];
  compute: string[];
  profile: string;
  art: string | null;
  tier1ArtId: string | null;
  modules: string[];
  diskLayout: string;
}

export interface ValidationResponse {
  valid: boolean;
  errors: string[];
  effectiveModules: string[];
  effectiveQuirks: string[];
  cachePolicy: CachePolicy;
}

export interface BlueprintResponse {
  id: string;
  shortCode: string;
  name: string;
  description: string;
  author: string;
  tags: string[];
  forksCount: number;
  downloadsCount: number;
  spec: BlueprintSpec;
  tier1Art: Record<string, unknown> | null;
  validation: ValidationResponse;
  flakeNix: string;
  createdAt: string;
}

export interface IsoEntry {
  filename: string;
  sizeBytes: number;
  sha256: string;
  downloadUrl: string;
}
