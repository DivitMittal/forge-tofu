## Terranix unit for the DivitMittal GitHub account.
## Compiles to `config.tf.json` (symlinked to `orgs/DivitMittal/config.tf.json`
## by the devshell). Edit here, then run `tofu -chdir=orgs/DivitMittal plan`.
##
## Schema (per repo): description, homepage_url, visibility, topics,
## delete_branch_on_merge. Optional: archived, has_issues, existing,
## workflow_permissions ("read" default | "write"), actions_can_create_prs
## (default true), renamed_from (current GitHub name of an existing repo
## that the next apply renames to this key).
## Sparse maps are intentional — the consuming module uses `try(...)` for
## absent keys, so omit fields that should fall back to their defaults.
_: let
  ## Archived repos share the same overrides; keep them DRY.
  mkArchived = base:
    base
    // {
      archived = true;
      has_issues = false;
    };

  archivedMovedRepos = [
    "kanata-service"
    "sync-android"
    "sync-macOS"
    "git-fun"
    "employee-management"
    "Hulk"
    "playbooks-4-windows"
    "professionalstay-site"
    "Lagrangian-Reconstruction"
  ];
in {
  imports = [
    ../lib
    ../modules/github
  ];

  forge = {
    unit.name = "DivitMittal";
    providers.github = {
      enable = true;
      owner = "DivitMittal";
    };
    encryption.enable = true;
  };

  ## Historical state moves (chained after the module -> root moved blocks in
  ## terranix/modules/github/repositories.nix).
  moved =
    map (name: {
      from = "github_repository.repos[\"${name}\"]";
      to = "github_repository.archived[\"${name}\"]";
    })
    archivedMovedRepos
    ++ [
      {
        from = "github_repository.repos[\"OS-nixCfg\"]";
        to = "github_repository.repos[\"infra-nixCfg\"]";
      }
      {
        from = "github_repository.repos[\"AudioResSwitcher-Raycast\"]";
        to = "github_repository.repos[\"AudioResSwitcher-Launcher\"]";
      }
      {
        from = "github_workflow_repository_permissions.repos[\"AudioResSwitcher-Raycast\"]";
        to = "github_workflow_repository_permissions.repos[\"AudioResSwitcher-Launcher\"]";
      }
      {
        from = "github_repository.repos[\"hammerspoon-nix\"]";
        to = "github_repository.repos[\"TLTR-userspace\"]";
      }
      {
        from = "github_workflow_repository_permissions.repos[\"hammerspoon-nix\"]";
        to = "github_workflow_repository_permissions.repos[\"TLTR-userspace\"]";
      }
      {
        from = "github_repository.repos[\"OS-nixCfg-secrets\"]";
        to = "github_repository.repos[\"secrets\"]";
      }
      {
        from = "github_workflow_repository_permissions.repos[\"OS-nixCfg-secrets\"]";
        to = "github_workflow_repository_permissions.repos[\"secrets\"]";
      }
    ];

  locals.actions_secret_sources = {
    profile_readme_token = "forge/github/profile_readme.age";
    awesome_github_token = "forge/github/awesome_stars.age";
    awesome_codeberg_token = "forge/codeberg.age";
    awesome_gitea_token = "forge/gitea.age";
    awesome_gitlab_token = "forge/gitlab.age";

    ## infra-nixCfg `dev` environment. ATTIC_TOKEN is the T2/T3 push token.
    infra_nixcfg_attic_token = "homelab/attic-push.age";
    ## Enable each source only when its age file exists, together with moving
    ## its declaration from pending_secrets to secrets below.
    # infra_nixcfg_ssh_private_key    = "ci/infra-nixCfg/ssh_private_key.age";
    ## Tailscale provider outputs are encrypted directly to these two paths by
    ## infra-nixCfg's `nix run .#tailscale-personal -- export-secrets` command.
    infra_nixcfg_ts_oauth_client_id = "ci/infra-nixCfg/ts_oauth_client_id.age";
    infra_nixcfg_ts_oauth_secret = "ci/infra-nixCfg/ts_oauth_secret.age";
    # infra_nixcfg_attic_darwin_token = "ci/infra-nixCfg/attic_darwin_token.age";
  };

  locals.repos = {
    ## ── Nix / Infrastructure ─────────────────────────────────────────────────

    "forge-tofu" = {
      description = "Nix data compiled by terranix, reconciled by OpenTofu: repositories, branch protection and Actions environments across GitHub, GitLab, Codeberg, gitea.com and SourceHut, one Terragrunt unit per forge";
      homepage_url = "";
      visibility = "public";
      topics = ["codeberg" "flake-parts" "gitea" "github" "github-actions" "gitlab" "iac" "infrastructure-as-code" "nix" "opentofu" "sourcehut" "terragrunt" "terranix"];
      delete_branch_on_merge = true;
    };
    "infra-nixCfg" = {
      description = "Multi-evaluator Nix monorepo converging NixOS, nix-darwin, Windows, Android, OpenWrt, k3s and OpenTofu control planes from typed options, with deploy-rs activation, agenix secrets and Nix-generated CI";
      homepage_url = "";
      visibility = "public";
      topics = ["agenix" "android" "deploy-rs" "flake-parts" "home-manager" "homelab" "infrastructure-as-code" "k3s" "kubernetes" "nix" "nix-darwin" "nix-flake" "nix-on-droid" "nixos" "nixos-wsl" "opentofu" "openwrt" "tailscale" "terranix" "windows"];
      delete_branch_on_merge = true;
    };
    "secrets" = {
      description = "Private agenix-encrypted age files and Home Manager modules, consumed as a flake-parts input by infra-nixCfg and across personal infrastructure";
      homepage_url = "";
      visibility = "private";
      topics = ["age" "agenix" "flake-parts" "home-manager" "nix" "nix-flake" "secrets-management"];
      delete_branch_on_merge = true;
    };
    "ai-nixCfg" = {
      description = "Home Manager modules for coding agents on Linux and macOS: one library of skills, commands, subagents and MCP servers rendered into native config for Claude Code, Codex, OpenCode and others";
      homepage_url = "";
      visibility = "public";
      topics = ["agent-skills" "ai-agents" "claude-code" "codex" "coding-agents" "copilot-cli" "flake-parts" "home-manager" "llm" "mcp" "model-context-protocol" "nix" "nix-flake" "nvfetcher" "opencode"];
      delete_branch_on_merge = true;
    };
    "quant-nixCfg" = {
      description = "Nix packages and NixOS and Home Manager modules for OpenBB, Qlib, NautilusTrader and OpenAlgo, built with uv2nix, plus a Python trading core with pre-trade risk gate, backtester and live runner";
      homepage_url = "";
      visibility = "private";
      topics = ["algorithmic-trading" "backtesting" "flake-parts" "home-manager" "nautilus-trader" "nix" "nix-flake" "nixos" "openalgo" "openbb" "python" "qlib" "quantitative-finance" "risk-management" "uv2nix"];
      delete_branch_on_merge = true;
      existing = false; # not yet created on GitHub — let Terraform create it, don't try to import it
    };
    "firefox-nixCfg" = {
      description = "One Firefox profile, deployed by Home Manager on Linux and macOS and nix-win on Windows: Betterfox prefs, enterprise policies, hash-pinned XPIs, containers, userChrome, fx-autoconfig and Tridactyl";
      homepage_url = "";
      visibility = "public";
      topics = ["autoconfig" "betterfox" "css" "firefox" "flake-parts" "fx-autoconfig" "home-manager" "javascript" "nix" "nix-flake" "sidebery" "tridactyl" "userchrome" "userscripts" "windows"];
      delete_branch_on_merge = true;
    };
    "term-nixCfg" = {
      description = "Home Manager modules for WezTerm, Kitty, Ghostty and Rex with tmux, Zellij, Byobu and GNU Screen, themed from one base16 palette, plus nvfetcher-tracked macOS binary packages";
      homepage_url = "";
      visibility = "public";
      topics = ["base16" "byobu" "flake-parts" "ghostty" "gnu-screen" "home-manager" "kitty" "lua" "nix" "nix-flake" "nvfetcher" "terminal" "terminal-emulator" "tmux" "wezterm" "zellij"];
      delete_branch_on_merge = true;
    };
    "Vim-Cfg" = {
      description = "Neovim configuration in Lua on NvChad and lazy.nvim, with LSP, Treesitter, conform.nvim, CodeCompanion and zk, plus a standalone Vimscript vimrc, consumed by infra-nixCfg through nix4nvchad";
      homepage_url = "";
      visibility = "public";
      topics = ["dotfiles" "flake-parts" "lazy-nvim" "lsp" "lua" "neovim" "neovim-config" "nix" "nvchad" "treesitter" "vim" "vimrc" "vimscript"];
      delete_branch_on_merge = true;
    };
    "Emacs-Cfg" = {
      description = "Doom Emacs configuration in Emacs Lisp with Evil, Vertico, Company, Treemacs and Org, consumed by infra-nixCfg as the doomDir of nix-doom-emacs-unstraightened";
      homepage_url = "";
      visibility = "public";
      topics = ["doom-emacs" "dotfiles" "emacs" "emacs-lisp" "evil-mode" "flake-parts" "nix" "org-mode" "vertico"];
      delete_branch_on_merge = true;
    };
    "TLTR-userspace" = {
      description = "Cross-platform userspace companion for TLTR: window management, pseudo-modifiers (F16/F17/Hyper) and pointer modes for macOS (Hammerspoon + yabai), Linux (Sway) and Windows (AutoHotkey v2 + Komorebi), packaged with Home Manager and nix-win modules";
      homepage_url = "";
      visibility = "public";
      topics = ["autohotkey" "automation" "flake-parts" "hammerspoon" "home-manager" "komorebi" "linux" "lua" "macos" "nix" "nix-flake" "nix-win" "sway" "tltr" "warpd" "window-management" "windows" "yabai"];
      delete_branch_on_merge = true;
    };
    "tidalcycles-nix" = {
      description = "Home Manager module for the TidalCycles signal chain: GHCi boot scripts, OSC targets, SuperCollider server and SuperDirt startup generated from one option tree, with latency and polyphony profiles";
      homepage_url = "";
      visibility = "public";
      topics = ["algorave" "flake-parts" "haskell" "home-manager" "live-coding" "midi" "music" "nix" "nix-flake" "osc" "supercollider" "superdirt" "tidalcycles"];
      delete_branch_on_merge = true;
    };
    "nix-android-extensions" = {
      description = "Typed nix-android modules and Python reconcilers for Android state beyond adb shell: KernelSU and Magisk policy, LSPosed settings, app preferences, managed restrictions, KOReader and Syncthing";
      homepage_url = "";
      visibility = "public";
      topics = ["adb" "android" "configuration-management" "flake-parts" "kernelsu" "koreader" "lsposed" "magisk" "nix" "nix-flake" "python" "root" "syncthing"];
      delete_branch_on_merge = true;
      existing = false;
    };
    "morphe-nexfusion" = {
      description = "Kotlin converter and manual GitHub Actions workflow that turn Morphe patch repositories into versioned NexFusion .nxb bundles for Android, published as releases with SHA-256 checksums";
      homepage_url = "";
      visibility = "public";
      topics = ["android" "android-modding" "flake-parts" "github-actions" "gradle" "kotlin" "morphe" "nexfusion" "nix"];
      delete_branch_on_merge = true;
      ## Created by hand as m1-nexfusion; imported under that name, then
      ## renamed in place. Drop this line once the apply has run.
      renamed_from = "m1-nexfusion";
    };

    ## ── AI / Machine Learning ────────────────────────────────────────────────

    "answerci" = {
      description = "Rust CLI for regression testing LLM answers: JSONL response capture into SQLite, regex mention and citation extraction, rank-weighted scoring, baseline diffs, and CI exit codes on citation-rate drops";
      homepage_url = "";
      visibility = "private";
      topics = ["answer-engine-optimization" "ci" "cli" "generative-engine-optimization" "llm" "llm-evaluation" "nix" "regression-testing" "rust" "sqlite"];
      delete_branch_on_merge = true;
      existing = false;
    };
    "citestage" = {
      description = "Deterministic answer-engine simulator in Rust: Markdown parsing, BM25 retrieval, lexical-overlap reranking and extractive synthesis over a local corpus, with stage-level diagnosis of citation failures";
      homepage_url = "";
      visibility = "public";
      topics = ["bm25" "cli" "generative-engine-optimization" "information-retrieval" "markdown" "nix" "rag" "reranking" "rust" "search-engine" "simulator"];
      delete_branch_on_merge = true;
      existing = false;
    };
    "DocAssist-LLM" = {
      description = "PyTorch LLaMA-style decoder (RoPE, RMSNorm, SwiGLU) with a training loop, alongside a Streamlit documentation search over PDF chunks with BGE embeddings, LangChain and Qdrant";
      homepage_url = "";
      visibility = "public";
      topics = ["deep-learning" "embeddings" "langchain" "llama" "llm" "nix" "python" "pytorch" "qdrant" "semantic-search" "streamlit" "transformer" "vector-search"];
      delete_branch_on_merge = true;
    };
    "CARLA-Autonomous-Driving" = {
      description = "Lane following in the CARLA simulator: a Keras CNN regresses steering angle from Canny edge maps of the RGB camera, with threshold throttle control and a Pygame view of camera, LiDAR and semantic LiDAR";
      homepage_url = "";
      visibility = "public";
      topics = ["autonomous-driving" "carla" "carla-simulator" "cnn" "computer-vision" "deep-learning" "keras" "lane-following" "lidar" "opencv" "pygame" "python" "self-driving-car" "tensorflow"];
      delete_branch_on_merge = true;
    };
    "Driver-Drowsiness-Detection" = {
      description = "Driver drowsiness scoring from webcam frames: OpenCV Haar cascades crop eye and face regions, and twin-branch Keras Siamese CNNs with an L1 distance layer compare eye-state and yawn pairs";
      homepage_url = "";
      visibility = "public";
      topics = ["computer-vision" "deep-learning" "drowsiness-detection" "haar-cascade" "jupyter-notebook" "keras" "opencv" "python" "siamese-network" "siamese-neural-network" "tensorflow"];
      delete_branch_on_merge = true;
    };
    "HybridTransformer-MFIF" = {
      description = "Multi-focus image fusion in PyTorch: DeiT-initialized patch embeddings, CrossViT-style cross-attention and focal modulation blocks, trained on Lytro with SSIM, VGG19 perceptual and gradient losses";
      homepage_url = "";
      visibility = "public";
      topics = ["computer-vision" "cross-attention" "crossvit" "deep-learning" "focal-transformer" "image-fusion" "multi-focus-image-fusion" "python" "pytorch" "transformer" "vision-transformer"];
      delete_branch_on_merge = true;
    };
    "CUDA-Transformer" = {
      description = "Paper on CUDA optimization of a Bayesian-Transformer for diabetic retinopathy detection: EfficientNetB0, Swin Transformer and Monte Carlo Dropout with cuDNN, kernel fusion, mixed precision and CUDA Graphs";
      homepage_url = "";
      visibility = "private";
      topics = ["bayesian-deep-learning" "cuda" "deep-learning" "diabetic-retinopathy-detection" "efficientnet" "gpu" "medical-imaging" "monte-carlo-dropout" "paper" "swin-transformer"];
      delete_branch_on_merge = true;
    };
    "ZestaAds" = {
      description = "Concept for a generative AI ad network: architecture notes covering LLM-personalized ad formats, bidding and a publisher API, with static HTML mockups of ads embedded in news article pages";
      homepage_url = "";
      visibility = "public";
      topics = ["adtech" "advertising" "concept" "generative-ai" "html" "mockup" "prototype"];
      delete_branch_on_merge = true;
    };
    "Zesta-Car-App" = {
      description = "License plate recognition app: an Expo React Native client sends base64 camera frames over WebSocket to a Node.js server that runs Ultralytics YOLO plate detection and EasyOCR text extraction in Python";
      homepage_url = "";
      visibility = "public";
      topics = ["computer-vision" "easyocr" "expo" "license-plate-recognition" "nodejs" "object-detection" "ocr" "opencv" "python" "react-native" "ultralytics" "websocket" "yolo"];
      delete_branch_on_merge = true;
    };
    "Blinkit-Churn-Analysis" = {
      description = "Customer churn classification on a 16k-row Blinkit dataset: ydata-profiling and Sweetviz EDA, H2O AutoML over XGBoost and deep learning candidates with variable importance, and a Power BI dashboard";
      homepage_url = "";
      visibility = "public";
      topics = ["automl" "churn-analysis" "churn-prediction" "customer-churn" "data-analysis" "eda" "h2o" "h2o-automl" "jupyter-notebook" "powerbi" "python" "sweetviz" "xgboost"];
      delete_branch_on_merge = true;
    };
    "Datathon-BigData" = {
      description = "AWS ETL for keyboard event logs: a Lambda function decompresses gzip objects in S3, then a PySpark job on Glue 4.0 filters by event time, flattens nested JSON and writes Parquet";
      homepage_url = "";
      visibility = "public";
      topics = ["apache-spark" "aws" "aws-glue" "aws-lambda" "aws-s3" "big-data" "data-engineering" "etl" "etl-pipeline" "parquet" "pyspark" "python"];
      delete_branch_on_merge = true;
    };

    ## ── Personal Tools / Projects ────────────────────────────────────────────

    "TLTR" = {
      description = "38-key, four-layer Colemak Mod-DH layout implemented in Kanata for macOS, Windows and Linux, QMK firmware on an RP2040 split keyboard, foot-pedal HID devices and Android touch layouts";
      homepage_url = "";
      visibility = "public";
      topics = ["arduino" "colemak" "colemak-dh" "ergonomic-keyboard" "foot-pedal" "home-manager" "kanata" "keyboard" "keyboard-layout" "keymap" "keymap-drawer" "nix" "qmk" "qmk-firmware" "rp2040" "split-keyboard" "unexpected-keyboard"];
      delete_branch_on_merge = true;
    };
    "PKMS" = {
      description = "Zettelkasten tooling over one private Markdown and Org vault: zk, Obsidian, org-roam, Aven tasks, tock and Timewarrior intervals, delivered as terminal and graphical Home Manager modules";
      homepage_url = "";
      visibility = "public";
      topics = ["flake-parts" "home-manager" "knowledge-management" "markdown" "nix" "obsidian" "org-mode" "org-roam" "pkm" "python" "second-brain" "timewarrior" "zettelkasten" "zk"];
      delete_branch_on_merge = true;
    };
    "MeriNetWorth" = {
      description = "Net worth aggregator for Indian accounts: parsers for bank, CDSL/NSDL demat, mutual fund and pension statements feed a Streamlit and Plotly dashboard with Upstox pricing and income tax estimates";
      homepage_url = "";
      visibility = "public";
      topics = ["dashboard" "data-visualization" "finance" "income-tax" "india" "net-worth" "nix" "pandas" "personal-finance" "plotly" "python" "streamlit" "upstox" "uv"];
      delete_branch_on_merge = true;
    };
    "hs-faust" = {
      description = "Haskell FFI bindings to the libfaust C Signal API: DSP signal graphs built from Haskell combinators and compiled to LLVM DSP factories or C++ source";
      homepage_url = "";
      visibility = "public";
      topics = ["audio" "bindings" "compiler" "digital-signal-processing" "dsl" "dsp" "faust" "ffi" "functional-programming" "haskell" "llvm" "nix"];
      delete_branch_on_merge = true;
    };
    "AudioResSwitcher-Launcher" = {
      description = "Raycast and Vicinae extensions for macOS that enumerate and set CoreAudio physical stream formats (sample rate, bit depth, channels) through Swift helpers, with a Raycast menu bar format readout";
      homepage_url = "";
      visibility = "public";
      topics = ["audio" "bit-depth" "coreaudio" "macos" "menubar" "nix" "raycast" "raycast-extension" "sample-rate" "swift" "typescript" "vicinae" "vicinae-extension"];
      delete_branch_on_merge = true;
    };
    "android-kvm" = {
      description = "Edge-triggered software KVM in Rust: captures host keyboard and mouse with lan-mouse crates and injects UHID reports into Android over ADB through the scrcpy control socket, with no app on the device";
      homepage_url = "";
      visibility = "public";
      topics = ["adb" "android" "flake-parts" "hid" "home-manager" "input-sharing" "keyboard" "kvm" "lan-mouse" "linux" "macos" "mouse" "nix" "rust" "scrcpy" "software-kvm" "uhid" "wayland"];
      delete_branch_on_merge = false;
    };
    "pedal-thoughtd" = {
      description = "Rust push-to-talk daemon: Arduino Uno foot pedal events over serial gate ffmpeg capture, whisper.cpp transcription and optional Ollama cleanup into Markdown notes, packaged as a Nix Home Manager module";
      homepage_url = "";
      visibility = "private";
      topics = ["arduino" "daemon" "ffmpeg" "foot-pedal" "home-manager" "local-first" "markdown" "nix" "ollama" "rust" "serial-communication" "speech-to-text" "whisper" "whisper-cpp"];
      delete_branch_on_merge = false;
    };
    "wled-assitant" = {
      description = "ESP32-S3 WLED desk ambient light: stock WLED v16.0.1 + usermod for TXS0108E OE, HTU21D and MQTT/HA, with HyperHDR Adalight over native USB";
      homepage_url = "";
      visibility = "public";
      topics = ["adalight" "ambient-lighting" "esp32" "esp32-s3" "home-assistant" "hyperhdr" "mqtt" "nix" "platformio" "wled" "ws2812b"];
      delete_branch_on_merge = true;
    };

    ## ── Dotfiles / Sync ──────────────────────────────────────────────────────

    "sync-windows" = {
      description = "Windows dotfiles tracked in place by a separate Git directory with the user profile as work tree: PowerShell, WezTerm, whkd, Kanata, Firefox and Tridactyl configs, plus Scoop and WinGet package lists";
      homepage_url = "";
      visibility = "public";
      topics = ["dotfiles" "dotfiles-windows" "firefox" "git" "kanata" "powershell" "scoop" "starship" "tridactyl" "wezterm" "whkd" "windows" "winget"];
      delete_branch_on_merge = false;
    };

    ## ── Profile / Meta ───────────────────────────────────────────────────────

    "CV-nixCfg" = {
      description = "Nix flake that renders a JSON Resume document written in Nix to a moderncv LaTeX PDF, XSD-checked Europass XML and Markdown, with CV content supplied by a separate flake input";
      homepage_url = "";
      visibility = "public";
      topics = ["cv" "europass" "flake-parts" "json-resume" "latex" "markdown" "moderncv" "nix" "nix-flake" "playwright" "python" "resume" "texlive"];
      delete_branch_on_merge = true;
    };
    "cv-data" = {
      description = "JSON Resume source as a Nix attribute set, consumed by CV-nixCfg as a non-flake input to generate LaTeX, Europass XML and Markdown";
      homepage_url = "";
      visibility = "private";
      topics = ["cv" "json-resume" "nix" "resume"];
      delete_branch_on_merge = false;
    };
    "DivitMittal" = {
      description = "GitHub profile README with SVG metrics, language and pinned-repository cards rendered hourly by GitHub Actions workflows that are generated from Nix";
      homepage_url = "";
      visibility = "public";
      topics = ["flake-parts" "github-actions" "github-metrics" "github-profile" "github-profile-readme" "nix" "profile-readme" "svg"];
      delete_branch_on_merge = false;
    };
    ".github" = {
      description = "Default community health files, issue and pull request templates, and repository standards for DivitMittal public repositories";
      homepage_url = "";
      visibility = "public";
      topics = ["community-health" "dot-github" "github" "templates"];
      delete_branch_on_merge = true;
    };
    "awesome" = {
      description = "Repository index across GitHub, GitLab, Codeberg, Gitea and SourceHut, generated by Python, with GitHub star lists reconciled from a TOML taxonomy through plan and apply";
      homepage_url = "";
      visibility = "public";
      topics = ["awesome" "awesome-list" "codeberg" "flake-parts" "foss" "github" "github-actions" "github-stars" "gitlab" "nix" "open-source" "python" "sourcehut"];
      delete_branch_on_merge = false;
    };

    ## ── Archived ─────────────────────────────────────────────────────────────

    "kanata-service" = mkArchived {
      description = "A macOS launchctl wrapper to run Kanata (keyboard remapper) on startup/load as a daemon.";
      homepage_url = "";
      visibility = "public";
      topics = ["bash" "kanata" "launchctl" "plist"];
      delete_branch_on_merge = false;
    };
    "sync-android" = mkArchived {
      description = "~/.* (Android)";
      homepage_url = "";
      visibility = "public";
      topics = ["android" "dotfiles" "dotfiles-android" "flake-parts" "nix"];
      delete_branch_on_merge = false;
    };
    "sync-macOS" = mkArchived {
      description = "Contains all dotfiles, config files, package-manager bundles, shell scripts, preferences files, etc., to setup macOS.";
      homepage_url = "";
      visibility = "public";
      topics = ["config" "doom" "dotfiles" "dotfiles-macos" "emacs" "mackup" "nvim" "raycast" "skhd" "vim" "yabai"];
      delete_branch_on_merge = false;
    };
    "git-fun" = mkArchived {
      description = "My first app on GitHub!";
      homepage_url = "";
      visibility = "public";
      topics = ["swift"];
      delete_branch_on_merge = false;
    };
    "employee-management" = mkArchived {
      description = "Flutter employee management cross-platform app";
      homepage_url = "";
      visibility = "public";
      topics = ["android" "cross-platform" "dart" "employee-management" "flutter" "ios"];
      delete_branch_on_merge = false;
    };
    "Hulk" = mkArchived {
      description = "Green or Red, Which one is your one?????";
      homepage_url = "";
      visibility = "public";
      topics = ["ios" "swift" "xcode"];
      delete_branch_on_merge = false;
    };
    "playbooks-4-windows" = mkArchived {
      description = "Ansible playbooks for Windows configuration management";
      homepage_url = "";
      visibility = "public";
      topics = ["ansible" "ansible-playbook" "windows" "windows-10" "windows-11" "nix" "flake-parts" "flakes"];
      delete_branch_on_merge = true;
    };
    "professionalstay-site" = mkArchived {
      description = "Professional Stay Homepage";
      homepage_url = "";
      visibility = "public";
      topics = ["nextjs" "nix" "reactjs" "shadcn-ui" "tailwindcss"];
      delete_branch_on_merge = true;
    };
    "Lagrangian-Reconstruction" = mkArchived {
      description = "Go implementation of Shamir's Secret Sharing via Lagrange interpolation for polynomial reconstruction.";
      homepage_url = "";
      visibility = "public";
      topics = ["direnv" "flakes" "golang" "lagrange-polynomial-interpolation" "nix" "shamir-secret-sharing"];
      delete_branch_on_merge = true;
    };
  };

  locals.actions_environments = {
    DivitMittal = {
      "profile-readme" = {
        existing = false;
        secrets = {
          PROFILE_README_TOKEN = "profile_readme_token";
        };
        variables = {};
      };
    };

    awesome = {
      "awesome-list" = {
        existing = false;
        secrets = {
          AWESOME_GITHUB_TOKEN = "awesome_github_token";
          AWESOME_CODEBERG_TOKEN = "awesome_codeberg_token";
          AWESOME_GITEA_TOKEN = "awesome_gitea_token";
          AWESOME_GITLAB_TOKEN = "awesome_gitlab_token";
        };
        variables = {};
      };
    };

    ## infra-nixCfg's CI environment. It existed long before forge-tofu, so it
    ## is imported (`existing = true`) rather than created; its settings match
    ## the module defaults, so adoption is a no-op on the environment itself.
    ## Applying overwrites each live secret with its decrypted age file, so the
    ## age files must hold the current values (or freshly rotated ones).
    "infra-nixCfg" = {
      dev = {
        existing = true;
        # Existing values remain untouched until their encrypted sources exist.
        secrets = {
          ATTIC_TOKEN = "infra_nixcfg_attic_token";
          TS_OAUTH_CLIENT_ID = "infra_nixcfg_ts_oauth_client_id";
          TS_OAUTH_SECRET = "infra_nixcfg_ts_oauth_secret";
        };
        pending_secrets = {
          SSH_PRIVATE_KEY = "infra_nixcfg_ssh_private_key";
          ATTIC_DARWIN_TOKEN = "infra_nixcfg_attic_darwin_token";
        };
        ## Both values are public (an age recipient and a Nix signing key),
        ## so they live in plaintext here once known. Until then the live
        ## variables stay unmanaged and untouched.
        variables = {};
        pending_variables = ["CACHE_ARTIFACT_RECIPIENT" "DARWIN_CACHE_PUBLIC_KEY"];
        ## Already set on GitHub: imported, not created, once moved into
        ## `variables` (creating an existing variable is a 409).
        existing_variables = ["CACHE_ARTIFACT_RECIPIENT"];
      };
    };
  };
}
