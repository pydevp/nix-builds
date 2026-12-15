# nix-builds

Nix builds cached in a dlpipe Nix binary cache (Cloudflare Workers static assets, indexed in D1).

- `.github/actions/nix-cache-build`: installs Nix with the cache as a substituter, builds flake
  installables with `--keep-going`, and pushes only the paths it had to build (also after a partly
  failed build). Without `signing-key` it only builds.
- `.github/actions/nix-cache-push`: pushes given store paths (with their closures, minus what
  cache.nixos.org serves).
- `ffmpeg-minimal/`: FFmpeg with `--disable-everything`, no external libraries, asm or docs; it only
  turns raw PCM into WAV. Built by `.github/workflows/ffmpeg-minimal.yml`.

The push runs `dlpipe-nix-cache` from a build pinned in the cache (the actions' `dlpipe` input), so
the runner needs the cache as a substituter, which `nix-cache-build` sets up.

Repository settings:

- secrets: `CF_ACCOUNT_ID`, `CF_API_TOKEN` (Workers Scripts: Edit + D1: Edit), `NIX_SIGNING_KEY`
- vars: `NIX_CACHE_URL`, `NIX_CACHE_PUBLIC_KEY`

Use from another repository:

```yaml
- uses: actions/checkout@v4
- uses: pydevp/nix-builds/.github/actions/nix-cache-build@main
  with:
    installables: .#default
    cache-url: ${{ vars.NIX_CACHE_URL }}
    cache-public-key: ${{ vars.NIX_CACHE_PUBLIC_KEY }}
    signing-key: ${{ secrets.NIX_SIGNING_KEY }}
    cloudflare-account-id: ${{ secrets.CF_ACCOUNT_ID }}
    cloudflare-api-token: ${{ secrets.CF_API_TOKEN }}
```
