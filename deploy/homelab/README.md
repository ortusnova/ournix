# Deploying Ournix onto the Homelab Seed + Talos Cluster

These manifests wire Ournix into the architecture defined in `~/dev/homelab`:
- **PostgreSQL + Attic** (`k8s/postgres.yaml`, `k8s/attic.yaml`) run on Talos, with Attic storing NAR chunks in Seed **MinIO** (`ournix-nix-cache` bucket).
- **FastAPI Backend & SvelteKit Frontend** (`web/backend/Containerfile`, `web/frontend/Containerfile`, `k8s/ournix-*.yaml`) push to Seed **zot** (`zot.lab/ournix/...`).
- **Seed Caddy** (`k8s/ingress-caddy.yaml`) terminates TLS with `step-ca` for `ournix.lab` and `cache.ournix.lab`, optionally gating write routes via **Authentik** `forward_auth`.
- **Forgejo CI** (`forgejo-ci/publish-ournix.yaml`) runs on the `taichi` runner to verify `nix flake check`, refresh `catalog.json`, push closures to Attic, and upload Generic ISOs to MinIO.

## Operator Steps

1. Create SOPS-encrypted `ournix-secrets` in `~/dev/homelab` (`postgres-password`, `backend-database-url`, `attic-jwt-secret`, `attic-public-key`, `minio-access-key`, `minio-secret-key`).
2. Create MinIO buckets `ournix-nix-cache` and `ournix-isos` on Seed MinIO.
3. Build and push container images to `zot.lab`:
   ```bash
   podman build -t zot.lab/ournix/backend:latest web/backend
   podman push zot.lab/ournix/backend:latest
   podman build -t zot.lab/ournix/frontend:latest web/frontend
   podman push zot.lab/ournix/frontend:latest
   ```
4. Apply K8s manifests and seed `ournix-catalog`:
   ```bash
   kubectl apply -f deploy/homelab/k8s/namespace.yaml
   nix eval .#catalog --json > /tmp/catalog.json
   kubectl -n ournix create configmap ournix-catalog --from-file=catalog.json=/tmp/catalog.json
   kubectl apply -f deploy/homelab/k8s/
   ```
