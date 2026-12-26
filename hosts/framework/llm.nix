# llama-swap sits where llama-server used to (port 8080), loads a model when a
# request names it, and unloads it once idle so games get the memory back.
{ lib, pkgs, ... }:

let
  # llama.cpp 1.2.0 downloads shaderc in the middle of the vulkan build, which
  # the nix sandbox blocks. These are the versions from its own
  # ggml/src/ggml-vulkan/cmake/shaderc/sources.json. Drop all of this once
  # plain `pkgs.llama-cpp-vulkan` builds.
  shadercSources = {
    shaderc = pkgs.fetchFromGitHub {
      owner = "google";
      repo = "shaderc";
      rev = "b64fd42c4a2a9d501c47aca5d3571f7673a5e9cc";
      hash = "sha256-T9+bpLgBQc3XmyMKL3l2Us6ZJ2d7LZJL/FpSCgA3OfE=";
    };
    glslang = pkgs.fetchFromGitHub {
      owner = "KhronosGroup";
      repo = "glslang";
      rev = "e1b562a8bed273a02f30b59b66a5d499793cede5";
      hash = "sha256-Dg51nelPWj19Ug1Eo2NFerDoSxEB0mo8VWsRWkNgcn8=";
    };
    spirv-tools = pkgs.fetchFromGitHub {
      owner = "KhronosGroup";
      repo = "SPIRV-Tools";
      rev = "ef96ed763b43b59b33b31b362f09a02b729fa1c9";
      hash = "sha256-EYMtZe3gcskWKgJ1VTS89poc/RyuzmcnJiOys5qfrwU=";
    };
    spirv-headers = pkgs.fetchFromGitHub {
      owner = "KhronosGroup";
      repo = "SPIRV-Headers";
      rev = "04fd3caa1e8267e4d95c806cad901181728e1006";
      hash = "sha256-RFOwYoGsiGKwUWQqhq2cruLM5oZZPALShn2cR7aUwGw=";
    };
  };
  shadercTree = pkgs.runCommand "shaderc-with-deps" { } ''
    cp -r ${shadercSources.shaderc} $out
    chmod -R u+w $out
    mkdir -p $out/third_party
    ${lib.concatMapStrings (dep: ''
      rm -rf $out/third_party/${dep}
      cp -r ${shadercSources.${dep}} $out/third_party/${dep}
    '') [ "glslang" "spirv-tools" "spirv-headers" ]}
    chmod -R u+w $out
  '';
  llama-cpp = (pkgs.llama-cpp.override { vulkanSupport = true; }).overrideAttrs (old: {
    nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs.python3 ];
    cmakeFlags = old.cmakeFlags ++ [
      (lib.cmakeFeature "GGML_VULKAN_SHADERC_SOURCE_DIR" "${shadercTree}")
    ];
  });
  llama-server = lib.getExe' llama-cpp "llama-server";
in
{
  # 54 GiB of the 64 can be mapped by the GPU
  boot.kernelParams = [
    "ttm.pages_limit=14155776"
    "amdgpu.gttsize=55296"
  ];

  environment.systemPackages = [ llama-cpp ];

  services.llama-swap = {
    enable = true;
    listenAddress = "0.0.0.0";
    port = 8080;
    settings = {
      healthCheckTimeout = 300;
      models."qwen3-next-80b" = {
        # FIXME: match this to the actual filename
        cmd = "${llama-server} --host 127.0.0.1 --port \${PORT} -m /data/models/Qwen3-Next-80B-A3B-Instruct-UD-Q4_K_XL.gguf -ngl 99 -c 32768 --no-mmap --jinja";
        ttl = 600; # seconds idle before unloading
      };
    };
  };

  # first to go if memory runs out
  systemd.services.llama-swap.serviceConfig.OOMScoreAdjust = 500;

  # reachable over tailscale, not the LAN
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 8080 ];
}
