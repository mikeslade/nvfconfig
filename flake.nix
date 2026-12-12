{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nvf.url = "github:notashelf/nvf";
  };

  outputs = inputs @ {
    self,
    flake-parts,
    nixpkgs,
    treefmt-nix,
    ...
  }:
    flake-parts.lib.mkFlake {inherit inputs;} {
      imports = [
        inputs.treefmt-nix.flakeModule
      ];
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
        "x86_64-darwin"
      ];
      perSystem = {
        config,
        self',
        inputs',
        pkgs,
        system,
        ...
      }: let
        neovimConfigured = inputs.nvf.lib.neovimConfiguration {
          inherit (nixpkgs.legacyPackages.${system}) pkgs;
          modules = [
            {
              config.vim = {
                # Enable custom theming options
                theme.enable = true;

                lsp.enable = true;
                lsp.presets.tailwindcss-language-server.enable = true;

                languages = {
                  enableTreesitter = true;
                  bash.enable = true;
                  html.enable = true;
                  markdown.enable = true;
                  nix.enable = true;
                  # nu.enable = true;
                  rust.enable = true;
                  sql.enable = true;
                  typescript.enable = true;
                };

                # lazy.plugins = {
                #   direnv.nvim = {
                #   # ^^^^^^^^^ this name should match the package.pname or package.name
                #     package = direnv-nvim;

                #     setupModule = "direnv";
                #     setupOpts = {option_name = false;};

                #     after = "print('direnv loaded')";
                #   };
                # };

                autocomplete.nvim-cmp.enable = true;
                statusline.lualine.enable = true;
                telescope.enable = true;
              };
            }
          ];
        };
      in {
        # `nix flake check` runs these, plus `treefmt` from treefmt-nix.
        checks = {
          # The configured neovim, as `nix run .` starts it.
          package = self'.packages.default;

          # `nvim --headless +qa` exits 0 and prints nothing on stderr, so
          # the config loads without errors.
          nvim-startup =
            pkgs.runCommand "nvim-startup" {
              nativeBuildInputs = [self'.packages.default];
            } ''
              export HOME=$TMPDIR XDG_CONFIG_HOME=$TMPDIR/config \
                XDG_DATA_HOME=$TMPDIR/data XDG_STATE_HOME=$TMPDIR/state \
                XDG_CACHE_HOME=$TMPDIR/cache
              nvim --headless +qa 2> stderr
              if [ -s stderr ]; then
                cat stderr >&2
                echo >&2
                echo "nvim wrote the above to stderr on startup" >&2
                exit 1
              fi
              touch $out
            '';

          # `statix check`, the lint `just check` runs.
          statix =
            pkgs.runCommand "statix" {
              nativeBuildInputs = [pkgs.statix];
              src = pkgs.lib.fileset.toSource {
                root = ./.;
                fileset = pkgs.lib.fileset.fileFilter (file: file.hasExt "nix") ./.;
              };
            } ''
              statix check $src
              touch $out
            '';
        };

        packages = {
          # Lets you run `nix run .` to start nixvim
          default = neovimConfigured.neovim;
        };

        # Add your auto-formatters here.
        # cf. https://numtide.github.io/treefmt/
        treefmt.config = {
          projectRootFile = "flake.nix";
          programs = {
            alejandra.enable = true;
            just.enable = true;
            # jsonfmt.enable = true;
            mdformat.enable = true;
            # prettier.enable = true;
            # rustfmt.enable = true;
            shfmt.enable = true;
            # stylua.enable = true;
            # yamlfmt.enable = true;
          };
        };

        devShells.default = pkgs.mkShell {
          inputsFrom = [
            config.treefmt.build.devShell
          ];
          nativeBuildInputs = with pkgs; [
            alejandra
            just
            statix
            nix-tree

            # so the shell doesn't get messed up
            bashInteractive
            bash-completion
          ];
        };
      };
    };
}
