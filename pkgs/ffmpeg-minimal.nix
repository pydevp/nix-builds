# FFmpeg with nearly everything off: every component, external library, autodetected
# dependency, assembly and doc, then only raw s16le PCM -> WAV (files and pipes) back on.
# `nix build .#ffmpeg-minimal`, then: ./result/bin/ffmpeg -f s16le -ar 44100 -ac 1 -i in.raw out.wav
{
  lib,
  stdenv,
  ffmpeg-headless,
}:
stdenv.mkDerivation {
  pname = "ffmpeg-minimal";
  inherit (ffmpeg-headless) version src;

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
    license = lib.licenses.lgpl21Plus;
  };
}
