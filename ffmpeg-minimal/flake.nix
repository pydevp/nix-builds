# A deliberately tiny FFmpeg: every component, external library, autodetected dependency,
# assembly and doc off, then only what's needed to turn raw PCM into a WAV file back on. It
# builds in a minute or two, which makes it a quick end-to-end check of the dlpipe Nix cache
# (.github/workflows/ffmpeg-minimal.yml).
#
#   nix build ./ffmpeg-minimal
#   ./result/bin/ffmpeg -f s16le -ar 44100 -ac 1 -i in.raw out.wav   # about all it can do
{
  description = "Minimal FFmpeg build (dlpipe Nix cache example)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs = {nixpkgs, ...}: let
    systems = ["x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin"];
    forAll = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
  in {
    packages = forAll (pkgs: rec {
      default = ffmpeg-minimal;
      ffmpeg-minimal = pkgs.stdenv.mkDerivation {
        pname = "ffmpeg-minimal";
        inherit (pkgs.ffmpeg-headless) version src;

        # FFmpeg's configure is hand-written: pass only its own flags. The libraries are static,
        # linked into bin/ffmpeg; postInstall drops them and the headers.
        dontDisableStatic = true;
        configurePlatforms = [];
        configureFlags = [
          "--disable-everything" # every codec, muxer, demuxer, parser, filter, protocol, ...
          "--disable-autodetect" # no system libraries picked up behind our back
          "--disable-asm"
          "--disable-doc"
          "--disable-network"
          "--disable-debug"
          "--disable-ffplay"
          "--disable-ffprobe"
          "--disable-avdevice"
          "--disable-swscale"
          "--enable-small" # optimise for size
          # Just enough to do something: raw s16le PCM in, WAV out, through files or pipes.
          "--enable-protocol=file,pipe"
          "--enable-demuxer=pcm_s16le"
          "--enable-decoder=pcm_s16le"
          "--enable-encoder=pcm_s16le"
          "--enable-muxer=wav"
          "--enable-filter=aresample,anull"
        ];
        enableParallelBuilding = true;
        postInstall = "rm -rf $out/lib $out/include $out/share";

        doInstallCheck = true;
        installCheckPhase = ''
          head -c 4410 /dev/zero > in.raw
          $out/bin/ffmpeg -hide_banner -f s16le -ar 44100 -ac 1 -i in.raw out.wav
          [ "$(head -c 4 out.wav)" = RIFF ]
        '';

        meta = {
          description = "FFmpeg with nearly everything disabled";
          mainProgram = "ffmpeg";
          license = pkgs.lib.licenses.lgpl21Plus;
        };
      };
    });
  };
}
