---
marp: true
lang: en-US
title: "Reproducible Container Builds with Nix on Google Cloud Build"
description: "How Nix pins container build inputs, and how to run, cache, rebuild, and publish those builds on Google Cloud Build."
theme: uncover
transition: fade
author: "Leonard Sheng Sheng Lee"
header: "[Reproducible Container Builds with Nix on Google Cloud Build](https://sheeeng.github.io/slides/reproducible-container-builds-with-nix-on-google-cloud-build/) | [DevLand 2027](https://my.doag.org/events/devland/2027/agenda/#agendaId.9384#eventDay.1804201200.)"
footer: "Built from [`__GIT_SHA__`](https://github.com/sheeeng/slides/commit/__GIT_REVISION__). Made with [Marp](https://marp.app/) by [Leonard Sheng Sheng Lee](https://github.com/sheeeng)."
paginate: true
_paginate: false
backgroundImage: url('https://raw.githubusercontent.com/NixOS/nixos-artwork/refs/heads/master/wallpapers/nix-wallpaper-nineish.png')
keywords: nix,nixos,gcp,google-cloud,containers,reproducibility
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

section.container-comparison .columns {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 24px;
  text-align: left;
}

section.container-comparison h3 {
  font-size: 28px;
  margin: 0 0 12px;
}

section.container-comparison pre {
  font-size: 19px;
  line-height: 1.35;
  margin: 0;
}

section.container-comparison .columns p {
  font-size: 22px;
  line-height: 1.3;
}

section.container-comparison > p {
  font-size: 24px;
}
section.dependency-graph h2 {
  font-size: 52px;
}

section.dependency-graph > p {
  font-size: 26px;
}

section.contact h2 {
  font-size: 52px;
  margin: 0 0 12px;
}

section.contact > p {
  font-size: 26px;
  margin: 10px 0;
}

section.contact img {
  width: 260px;
  height: 260px;
  padding: 16px;
  background: white;
}
section.workflows h2 {
  font-size: 48px;
  margin: 0 0 48px;
}

section.workflows .workflow-options {
  display: grid;
  grid-template-columns: minmax(0, 1fr) minmax(0, 1fr);
  gap: 56px;
  text-align: left;
  margin-bottom: 40px;
}

section.workflows .workflow-options h3 {
  font-size: 32px;
  line-height: 1.25;
  margin: 0 0 24px;
}

section.workflows .workflow-options p {
  font-size: 28px;
  line-height: 1.45;
  margin: 12px 0;
}

section.workflows .workflow-options code {
  font-size: 22px;
}

section.workflows > p {
  font-size: 28px;
  line-height: 1.4;
  margin: 0;
}

section.verification h2 {
  font-size: 44px;
  margin: 0 0 12px;
}

section.verification pre {
  font-size: 20px;
  line-height: 1.25;
  margin: 8px 0;
}

section.verification > p {
  font-size: 24px;
  line-height: 1.3;
  margin: 10px 0;
}
section.code-comparison .columns > div {
  display: grid;
  grid-template-rows: auto 1fr auto;
  min-width: 0;
}

section.code-comparison .columns pre {
  box-sizing: border-box;
  width: 100%;
  max-width: none;
  margin: 0;
  align-self: stretch;
  height: 246px;
  background: var(--color-background-code);
  --preserve-aspect-ratio: xMinYMin meet;
}

section.code-comparison .columns pre > code {
  box-sizing: border-box;
  min-width: 0;
  width: 100%;
  margin: 0;
  background: transparent;
}

section.code-comparison .columns p {
  margin: 12px 0 0;
}
section.inspected-dependencies h2 {
  font-size: 48px;
  margin: 0 0 12px;
}

section.inspected-dependencies pre {
  font-size: 20px;
  line-height: 1.3;
  margin: 8px 0 16px;
}

section.inspected-dependencies > p {
  font-size: 24px;
  margin: 10px 0;
}
section.closing-summary h2 {
  font-size: 52px;
}

section.closing-summary ol {
  font-size: 28px;
  line-height: 1.4;
  text-align: left;
}

section.closing-summary li {
  margin: 12px 0;
}
section.shared-layers h2 {
  font-size: 56px;
  margin: 0 0 32px;
}

section.shared-layers .columns {
  gap: 32px;
  margin-bottom: 24px;
}

section.shared-layers .columns > div {
  min-width: 0;
}

section.shared-layers .columns pre {
  box-sizing: border-box;
  width: 100%;
  max-width: none;
  height: 140px;
  margin: 0;
  background: var(--color-background-code);
  --preserve-aspect-ratio: xMinYMin meet;
}

section.shared-layers .columns pre > code {
  box-sizing: border-box;
  min-width: 0;
  width: 100%;
  margin: 0;
  background: transparent;
}

section.shared-layers > p {
  font-size: 26px;
  line-height: 1.4;
  margin: 12px 0 0;
}

section.shared-layers > p:last-of-type {
  font-size: 22px;
}
section.java-toolchain h2 {
  font-size: 54px;
  margin: 0 0 20px;
}

section.java-toolchain pre {
  font-size: 24px;
  line-height: 1.2;
  margin: 0 0 16px;
  --preserve-aspect-ratio: xMidYMid meet;
}

section.java-toolchain pre > code {
  min-width: 0;
  margin: 0 auto;
}

section.java-toolchain > p {
  font-size: 26px;
  line-height: 1.3;
  margin: 8px 0;
}
</style>

## <!--fit--> Reproducible Container Builds

<!-- markdownlint-disable MD026 -->

### with Nix on Google Cloud Build

<!--
[1 minute]

Welcome. This talk is about builds you can repeat, and how to check that they repeat.
-->

---

## About This Talk

Leonard Sheng Sheng Lee

[github.com/sheeeng](https://github.com/sheeeng)

<!--
[1 minute]

Short introduction. The talk follows one pipeline from a Dockerfile problem to a checked, published image.
-->

---

## Dockerfiles Describe Steps

```dockerfile
FROM alpine:3.5
RUN apk add --update py2-pip
RUN pip install --upgrade pip
```

Which Alpine contents? Which `py2-pip` version? Which `pip`?

<!--
[3 minutes]

Example after David Wagner, "Building container images with Nix". The file lists steps. It does not list dependencies.
-->

---

## Why the Same Commit Builds Differently

- A base image tag can move.
- Package installs without exact versions change between runs.
- Build tools stay in the final image.
- Several package managers run in one file.

<!--
[3 minutes]

These are the four problems from Wagner's post. When inputs are not pinned, two CI builds can differ, and nothing tells you why.
-->

---

## Nix Describes Dependencies

You list what the image needs.

Nix builds it and copies in only its dependencies.

<!--
[2 minutes]

The build system captures the dependencies. The Dockerfile tricks work around a build system that does not.
-->

---

## Pinned Inputs

```nix
inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
```

`flake.lock` records the exact revision.

<!--
[2 minutes]

The lock file turns a moving branch into one fixed revision. Update the pin on purpose, not by accident.
-->

---

## What Reproducible Means Here

Same pinned inputs, same build.

No version changes unless you update a pin.

Not a promise of identical bytes.

<!--
[3 minutes]

Nix output paths come from the inputs, not from the output bytes. Farid Zakaria makes the same point in "The Nix sandbox is a hidden input".
-->

---

## What Can Still Differ

- Embedded build dates
- Parallel nondeterminism
- CPU feature detection
- The sandbox itself

<!--
[3 minutes]

These can change output bytes even with pinned inputs. So we rebuild and compare, instead of assuming.
-->

---

## dockerTools

```nix
packages.x86_64-linux.image = pkgs.dockerTools.buildLayeredImage {
  name = "hello-nix";
  tag = "demo";
  contents = [ pkgs.hello ];
  config.Cmd = [ "${pkgs.hello}/bin/hello" ];
};
```

<!--
[3 minutes]

The function takes a name, contents, and a command. It returns a derivation that builds an image archive.
-->

---

## Only the Runtime Closure

No shell. No package manager. No build tools.

Only the program and what it needs to run.

<!--
[2 minutes]

The image holds the runtime closure of the listed contents.
-->

---

## A Nix Step in Cloud Build

```yaml
steps:
  - name: nixos/nix@sha256:c6d705b3a31501522d4492c4c136d785618a593ea0f30a6be1cbf3e5d8e0fc90
    entrypoint: sh
    args: ["build-and-push.sh"]
options:
  logging: CLOUD_LOGGING_ONLY
```

Pin the builder image by digest.

<!--
[3 minutes]

A Cloud Build step is a container. The Nix image is a step like any other. Pin it, or the pipeline floats again.
-->

---

## Does the Sandbox Work in Cloud Build?

Yes, in the test I ran.

Nix 2.36.1, `sandbox = true`, build succeeded in 35 seconds.

A trivial derivation, not an image yet.

<!--
[2 minutes]

This was the first test. It used the default builder pool and no extra privileges.
-->

---

## New Project, New Problems

- The Cloud Build API was disabled.
- The default service account could not use the default logs bucket.
- The fix: `logging: CLOUD_LOGGING_ONLY`.

<!--
[3 minutes]

These errors cost time in a new project. Read the error text. It names the cause.
-->

---

## A Binary Cache in Cloud Storage

Each step starts with an empty Nix store.

Sign the store paths. Copy them to a bucket with `gcloud storage rsync`. Copy them back. Build with no local builds.

<!--
[4 minutes]

A binary cache is a directory of files. The native s3 route needs HMAC keys, so this talk uses a file cache.
-->

---

## Publishing with skopeo

```bash
skopeo --insecure-policy copy docker-archive:result \
  docker://REGION-docker.pkg.dev/PROJECT/REPOSITORY/hello-nix:demo
```

The step gets a token from the metadata server.

The container has no signature policy file, so `skopeo` needs `--insecure-policy`.

<!--
[3 minutes]

skopeo copies the Nix built archive to Artifact Registry without a Docker daemon.
-->

---

## Rebuild and Compare

```bash
nix build .#image --rebuild
```

Then compare the layer identifiers of the local archive and the pushed image.

<!--
[4 minutes]

The rebuild fails when the output differs. The layer comparison checks what the registry holds.
-->

---

## Measured Results

Build `dbd3fd15`, 2 minutes 51 seconds.

- Sandbox: `sandbox=ok`
- Rebuild: `rebuild=identical`
- Push: `push=ok`
- Layers: `diff-ids=match`
- Cache round trip: `cache-roundtrip=ok`

One builder, one image. Other builders can differ.

<!--
[2 minutes]

These are the lines the pipeline printed. The first run failed at the push, because the container had no signature policy file. The second run passed.
-->

---

## Takeaways

- Describe dependencies, not steps.
- Pin every input, including the builder image.
- Reproducible means same inputs, not guaranteed same bytes.
- Rebuild and compare. A mismatch is a signal to investigate.

<!--
[2 minutes]

Four points to remember.
-->

---

<!-- _class: contact -->

## Resources

[Wagner: Building container images with Nix](https://thewagner.net/blog/2021/02/25/building-container-images-with-nix/)

[Zakaria: The Nix sandbox is a hidden input](https://fzakaria.com/2026/07/30/the-nix-sandbox-is-a-hidden-input)

![QR code for the slides](assets/qr-slides.svg)

<!--
[1 minute]

Questions.
-->
