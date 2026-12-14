{
  config,
  unstable,
  llm-agents,
  ...
}:
let
  link = path: config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/dotfiles/${path}";
in
{
  home = {
    username = "tudor";
    homeDirectory = "/home/tudor";
    # Home Manager installs the tools that mise.toml lists for macOS and Debian.
    # mise reads this setting only from the environment, not from its config.
    sessionVariables.MISE_IGNORED_CONFIG_PATHS = "${config.home.homeDirectory}/dotfiles/mise.toml";
    stateVersion = "26.05";
    packages =
      import ./packages.nix { pkgs = unstable; }
      ++ (with llm-agents; [
        claude-code
        codex
        cursor-agent
        agent-browser
        opencode
        terminal-browser
        (unstable.writeShellScriptBin "agent" ''exec ${cursor-agent}/bin/cursor-agent "$@"'')
      ])
      ++ (with unstable; [
        bitwarden-cli
        immich-go
        ctx7
        zsh
        mise
        starship
        eza
        zoxide
        fd
        ripgrep
        lazygit
        lazydocker
        tmux
        fastfetch
        dust
        scc
        tokei
        ast-grep
        difftastic
        git-lfs
        tree-sitter
        shfmt
        stylua
        taplo
        yamlfmt
        uv
        ruff
        go
        bun
        pnpm
        pandoc
        typst
        yt-dlp
        rclone
        gnumake
        unzip
        btop
        htop
        beam.packages.erlang_29.erlang
        beam.packages.erlang_29.elixir_1_20
        chromium
        (callPackage ./pkgs/tokenburnmarket { })
      ]);
    activation.zshStateDirs = config.lib.dag.entryAfter [ "writeBoundary" ] ''
      run mkdir -p -m 0700 "$HOME/.local/state/zsh" "$HOME/.local/share/zsh"
    '';
    file = {
      ".zshrc".source = link "configs/zsh/zshrc";
      ".zshenv".source = link "configs/zsh/zshenv";
      ".tmux.conf".source = link "configs/tmux/tmux.conf";
      ".gitignore_global".source = link "gitconfig/gitignore_global";
      ".gitconfig".source = link "gitconfig/gitconfig";
      ".gitconfig-pythia".source = link "gitconfig/gitconfig-pythia";
      ".gitconfig-cave".source = link "gitconfig/gitconfig-cave";
      ".gitconfig.local".text = ''
        [commit]
        	gpgsign = false
      '';
      ".local/share/zsh/nix.zsh".text = ''
        source "${config.home.profileDirectory}/etc/profile.d/hm-session-vars.sh"
        export PATH="${config.home.profileDirectory}/bin:/nix/var/nix/profiles/default/bin:$PATH"
        eval "$(${config.programs.direnv.package}/bin/direnv hook zsh)"
      '';
      ".local/share/zsh-defer".source = "${unstable.zsh-defer}/share/zsh-defer";
      ".local/share/zsh-syntax-highlighting".source =
        "${unstable.zsh-syntax-highlighting}/share/zsh-syntax-highlighting";
      ".local/share/zsh-history-substring-search".source =
        "${unstable.zsh-history-substring-search}/share/zsh-history-substring-search";
    };
  };
  programs.nh = {
    enable = true;
    package = unstable.nh;
    flake = "${config.home.homeDirectory}/dotfiles/nix";
    clean = {
      enable = true;
      dates = "weekly";
      extraArgs = "--keep 3";
    };
  };
  programs.direnv = {
    enable = true;
    package = unstable.direnv;
    nix-direnv.enable = true;
    enableZshIntegration = false;
  };
  xdg.configFile = {
    "zsh".source = link "configs/zsh";
    "starship.toml".source = link "configs/starship/starship.toml";
    "tmux".source = link "configs/tmux";
    "nvim".source = link "nvim";
    "rex".source = link "configs/rex";
    "mise/config.toml".text = ''
      [settings]
      all_compile = false
      disable_tools = ["erlang", "elixir"]
      trusted_config_paths = ["~/.t3/worktrees"]
    '';
  };
}
