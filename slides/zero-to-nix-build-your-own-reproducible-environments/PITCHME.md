---
marp: true
lang: en-US
title: "Zero to Nix: Build Your Own Reproducible Environments"
description: "A hands-on walk from the Nix language to derivations, flakes, development shells, and Home Manager, building one small reproducible utility at every step."
theme: uncover
transition: fade
author: "Leonard Sheng Sheng Lee"
header: "[Zero to Nix: Build Your Own Reproducible Environments](https://sheeeng.github.io/slides/zero-to-nix-build-your-own-reproducible-environments/) | [Booster Conference 2027](https://www.boosterconf.no/2027/program/wednesday/9_short_talks_and_workshops/dreggen_7/zero-to-nix-build-your-own-reproducible-environments/)"
footer: "Built from [`__GIT_SHA__`](https://github.com/sheeeng/slides/commit/__GIT_REVISION__). Made with [Marp](https://marp.app/) by [Leonard Sheng Sheng Lee](https://github.com/sheeeng)."
paginate: true
_paginate: false
backgroundImage: url('https://raw.githubusercontent.com/NixOS/nixos-artwork/refs/heads/master/wallpapers/nix-wallpaper-nineish.png')
keywords: nix,flakes,derivations,home-manager,reproducibility
---

<!-- markdownlint-disable MD033 -->
<style>
@import url('https://cdn.jsdelivr.net/npm/@fortawesome/fontawesome-free@7.1.0/css/all.min.css');

/* Use Noto Emoji font. */
/* https://github.com/orgs/marp-team/discussions/315#discussioncomment-2863387 */

@import url(https://fonts.googleapis.com/css2?family=Noto+Color+Emoji);

/* Override Uncover theme. */
section {
  font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Oxygen, Ubuntu, Cantarell, 'Open Sans', 'Helvetica Neue', sans-serif, "Noto Color Emoji";
}

/* Apply to every slide. */
section {
  background-image: url('assets/nix-wallpaper-nineish.webp');
  background-size: cover; /* contain; */
  background-position: center;
  background-repeat: no-repeat;
}

footer {
  color: #000000;
  font-size: 0.5rem;
}

/* Pagination "X / Y" — from neobeam. */
section::after {
  font-size: 1rem;
  padding-right: 0.4em;
  padding-bottom: 0.4em;
  content: attr(data-marpit-pagination) ' / ' attr(data-marpit-pagination-total);
}

span[class^="nix-snowflake-"] {
  display: inline-block;
  width: 1em;
  height: 1em;
  background-repeat: no-repeat;
  background-position: center;
  background-size: contain;
  vertical-align: middle;
}

span.nix-snowflake-colours {
  background-image: url('assets/nix-snowflake-colours.svg');
}

span.nix-snowflake-rainbow {
  background-image: url('assets/nix-snowflake-rainbow.svg');
}

span.nix-snowflake-white {
  background-image: url('assets/nix-snowflake-white.svg');
}

/* Fit the Uncover theme decorative quotation marks to the quoted text. */
blockquote {
  width: fit-content;
  margin-left: auto;
  margin-right: auto;
}
</style>

## <!--fit--> Zero to Nix

<!-- markdownlint-disable MD026 -->

### Build Your Own Reproducible Environments

<!--
[30 seconds]

Presenter timing: this is a short talk followed by a hands-on workshop.
Aim for 10 minutes of slides, then hand off to the exercises repository.

We are going from zero Nix knowledge to a working, reproducible
development environment, one small step at a time.
-->

<br/>
<picture>
  <source srcset="https://fonts.gstatic.com/s/e/notoemoji/latest/2744/512.webp" type="image/webp">
  <img src="https://fonts.gstatic.com/s/e/notoemoji/latest/2744/512.gif" alt="❄️" width="128" height="128">
</picture>

---

## Today's Path

1. The Nix language. <span class="nix-snowflake-white"></span>
2. Derivations, with Nixpkgs.
3. Flakes and development shells.
4. A reproducible home, with Home Manager.

Every step builds the same small tool, `nix-greet`. ❓

<!--
[45 seconds]

We will not jump straight to flakes.

Each step adds exactly one new idea on top of the last one, and we keep
rebuilding the same tiny greeting program so the only thing that changes
is the Nix concept, not the problem.
-->

---

## Why "Reproducible"?

🧑‍💻 It built on my laptop.

🚚 It shipped to a teammate's laptop.

🤔 Why does it *not* build there?

<!--
[45 seconds]

The usual culprits: a different package manager version, a different
compiler on PATH, an environment variable nobody wrote down.

Nix fixes every input to the build, not only the output, so the same
expression evaluates to the same result on any machine.
-->

---

## Step 1: The Nix Language

```nix
let
  pkgs = import <nixpkgs> { };
in
pkgs.writeShellApplication {
  name = "nix-greet";
  text = ''
    echo "Hello from the Nix language!"
  '';
}
```

`nix-build` evaluates this expression and links the result as `./result`.

<!--
[90 seconds]

Nix is a lazy, purely functional language first, a package manager
second.

`writeShellApplication` is a Nixpkgs helper: give it a name and a body,
and it produces a derivation for an executable script.

This is the full exercise for step 1 in the workshop repository.
-->

---

## Step 2: Derivations

```nix
pkgs.stdenv.mkDerivation {
  pname = "nix-greet";
  version = "0.1.0";
  src = ./.;
  dontUnpack = true;
  installPhase = ''
    install -D greet.sh $out/bin/nix-greet
    patchShebangs $out/bin/nix-greet
  '';
}
```

`writeShellApplication` is sugar; `stdenv.mkDerivation` is the primitive
underneath it, and underneath every package in Nixpkgs.

<!--
[90 seconds]

Step 2 swaps the helper for the raw derivation it wraps, so attendees see
the `src`, `installPhase`, and `patchShebangs` that Nixpkgs packages use
every day.
-->

---

## Step 3: Flakes and Development Shells

```nix
{
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  outputs = { self, nixpkgs, ... }: /* … */ {
    packages.default = nix-greet;
    devShells.default = pkgs.mkShell {
      packages = [ nix-greet pkgs.jq ];
    };
  };
}
```

`nix build` and `nix develop` now work without `<nixpkgs>` on `NIX_PATH`.

<!--
[90 seconds]

A flake pins its own `nixpkgs` input in a lockfile, so the environment no
longer depends on whatever channel happens to be configured on the
machine.

`nix develop` drops attendees into a shell where `nix-greet` and `jq` are
already on `PATH`.
-->

---

## Step 4: A Reproducible Home

```nix
homeConfigurations.workshop = home-manager.lib.homeManagerConfiguration {
  inherit pkgs;
  modules = [{
    home.username = "workshop";
    home.homeDirectory = "/home/workshop";
    home.stateVersion = "24.11";
    home.packages = [ nix-greet ];
  }];
};
```

The same `nix-greet` package, now declared as part of a user's environment.

<!--
[75 seconds]

Home Manager turns "install these packages and dotfiles" into a
declarative, version-controlled configuration, built from the same
Nixpkgs and the same flake inputs as steps 1 through 3.
-->

---

## Your Turn: the Workshop

Clone the exercises and pick up where the slides left off.

```console
git clone https://github.com/sheeeng/zero-to-nix-workshop.git
cd zero-to-nix-workshop
```

Four numbered directories, each with an `exercise` and a `solution`. ❓

<!--
[30 seconds]

Hand off here. Point attendees at the repository README, and give the
room the rest of the session to work through the four exercises at their
own pace.
-->

---

## Thank You

<span class="nix-snowflake-colours"></span> **Leonard Sheng Sheng Lee**

[github.com/sheeeng](https://github.com/sheeeng)

Slides: [sheeeng.github.io/slides/zero-to-nix-build-your-own-reproducible-environments](https://sheeeng.github.io/slides/zero-to-nix-build-your-own-reproducible-environments/)

Exercises: [github.com/sheeeng/zero-to-nix-workshop](https://github.com/sheeeng/zero-to-nix-workshop)
