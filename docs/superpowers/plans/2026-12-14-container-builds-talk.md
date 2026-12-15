# Container Builds Talk Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a Marp deck for the talk "Reproducible Container Builds with Nix on Google Cloud Build", with deck tests and a pipeline test that checks every technical claim in the abstract.

**Architecture:** The deck is a new folder that copies the existing deck pattern. The pipeline test is a staged `cloudbuild.yaml` driven by one runner script. Every step in the pipeline runs in a pinned `nixos/nix` container, and every tool comes from a pinned nixpkgs through `flake.lock`.

**Tech Stack:** Marp CLI, Node.js `node --test`, Nix flakes, `pkgs.dockerTools`, `skopeo`, Google Cloud Build, Artifact Registry, Cloud Storage.

**Spec:** [2026-12-14-container-builds-talk-design.md][spec]

## Global Constraints

- The deck folder is `slides/reproducible-container-builds-with-nix-on-google-cloud-build/`.
- Do not edit `talks.toml` or any other deck.
- `run-test.sh` reads `GOOGLE_CLOUD_PROJECT` and `GOOGLE_CLOUD_REGION`. Neither has a default.
- The builder image is `nixos/nix@sha256:c6d705b3a31501522d4492c4c136d785618a593ea0f30a6be1cbf3e5d8e0fc90`.
- nixpkgs is pinned by `demo/flake.lock`.
- Every Cloud Build step sets `logging: CLOUD_LOGGING_ONLY` through the file level `options`.
- The runner deletes the repository and the bucket on exit, also when the build fails.
- No em dash and no `TODO`, `TBD`, or `FIXME` in the deck.
- Every number or result on a slide comes from a test run.
- Use GNU long options in shell commands on the host. Inside the `nixos/nix` container, use the short option where the container tool has no long option.
- Commit with `git commit --signoff`. Add this trailer to every commit message: `Assisted-by: Claude Code CLI ([Claude Sonnet 5.5](https://models.dev/models/anthropic/claude-sonnet-5-5/))`.
- Do not push. If the pre-commit hook fails because a binary is missing, stop and ask the user before you use `--no-verify`.

## File Structure

| Path | Responsibility |
| --- | --- |
| `slides/<deck>/PITCHME.md` | The Marp deck. |
| `slides/<deck>/package.json`, `package-lock.json`, `marp.config.mjs`, `themes/` | Build setup copied from an existing deck. |
| `slides/<deck>/assets/` | Wallpaper, snowflakes, and QR code. |
| `slides/<deck>/test/deck.test.mjs` | Deck tests. |
| `slides/<deck>/demo/flake.nix`, `flake.lock` | The container image with pinned inputs. |
| `slides/<deck>/demo/cloudbuild.yaml` | The staged pipeline. |
| `slides/<deck>/demo/build-and-push.sh` | Stage 1: build, rebuild, sign, cache, push, compare. |
| `slides/<deck>/demo/sync-cache.sh` | Stage 2: copy the cache to Cloud Storage and back. |
| `slides/<deck>/demo/restore.sh` | Stage 3: rebuild from the cache with no local builds. |
| `slides/<deck>/demo/run-test.sh` | The runner. |
| `.github/workflows/github-pages.yml` | CI wiring. |

In this plan, `<deck>` means `reproducible-container-builds-with-nix-on-google-cloud-build`.

---

### Task 1: Deck Scaffold and Deck Tests

**Files:**

- Create: `slides/<deck>/` with the files copied below.
- Create: `slides/<deck>/test/deck.test.mjs`
- Create: `slides/<deck>/PITCHME.md`

**Interfaces:**

- Produces: a deck that builds with `npm run deck`, and `npm test` in the deck folder. Task 2 appends slides to `PITCHME.md` and adds a test to `deck.test.mjs`.

- [ ] **Step 1: Copy the build setup**

Run from the repository root:

```bash
deck=slides/reproducible-container-builds-with-nix-on-google-cloud-build
source=slides/reproducible-environments-docker-vs-nix
mkdir --parents "$deck/assets" "$deck/test" "$deck/demo"
cp --recursive "$source/themes" "$deck/themes"
cp "$source/marp.config.mjs" "$source/package.json" "$source/package-lock.json" "$deck/"
cp "$source/assets/nix-wallpaper-nineish.webp" "$deck/assets/"
cp "$source"/assets/nix-snowflake-*.svg "$deck/assets/"
perl -pi -e 's/reproducible-environments-docker-vs-nix/reproducible-container-builds-with-nix-on-google-cloud-build/g' "$deck/package.json" "$deck/package-lock.json"
```

- [ ] **Step 2: Add the test script**

In `slides/<deck>/package.json`, add this line as the first entry of `scripts`:

```json
    "test": "node --test",
```

- [ ] **Step 3: Install dependencies**

```bash
npm ci --prefix "$deck"
```

Expected: the install finishes without errors.

- [ ] **Step 4: Write the failing tests**

Create `slides/<deck>/test/deck.test.mjs`:

```javascript
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { existsSync, mkdtempSync, readFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";

const deckDirectory = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const deckUrl =
  "https://sheeeng.github.io/slides/reproducible-container-builds-with-nix-on-google-cloud-build/";
const agendaUrl =
  "https://my.doag.org/events/devland/2027/agenda/#agendaId.9384#eventDay.1804201200.";

const source = readFileSync(join(deckDirectory, "PITCHME.md"), "utf8");
const frontMatterMatch = source.match(/^---\n([\s\S]*?)\n---\n/);
assert.ok(frontMatterMatch, "PITCHME.md must start with front matter");
const frontMatter = frontMatterMatch[1];
const body = source
  .slice(frontMatterMatch[0].length)
  .replace(/<style>[\s\S]*?<\/style>/, "");

test("front matter has the required keys", () => {
  for (const key of ["marp", "title", "description", "theme", "author", "header", "footer", "paginate"]) {
    assert.match(frontMatter, new RegExp(`^${key}: `, "m"), `missing ${key}`);
  }
  assert.match(frontMatter, /^marp: true$/m);
  assert.match(frontMatter, /^theme: uncover$/m);
});

test("header links the deck and the event", () => {
  const header = frontMatter.match(/^header: (.*)$/m)[1];
  assert.ok(header.includes(deckUrl), "header must link the deck URL");
  assert.ok(header.includes(agendaUrl), "header must link the DevLand 2027 agenda");
});

test("deck has no placeholders and no em dash", () => {
  assert.doesNotMatch(body, /\b(TODO|TBD|FIXME)\b/);
  assert.doesNotMatch(body, /—/);
});

test("deck builds to HTML", () => {
  const output = join(mkdtempSync(join(tmpdir(), "deck-")), "index.html");
  execFileSync(
    "node",
    [resolve(deckDirectory, "../../scripts/marp-with-git-sha.mjs"), "PITCHME.md", "--output", output],
    { cwd: deckDirectory, stdio: "pipe" },
  );
  assert.ok(existsSync(output));
  assert.match(
    readFileSync(output, "utf8"),
    /<title>Reproducible Container Builds with Nix on Google Cloud Build<\/title>/,
  );
});
```

- [ ] **Step 5: Run the tests and see them fail**

```bash
npm test --prefix "$deck"
```

Expected: FAIL. `PITCHME.md` does not exist.

- [ ] **Step 6: Create the deck with front matter, style, and title slide**

Copy the style block from the existing deck. Lines 1 to 17 are its front matter and lines 18 to 303 are the style block:

```bash
sed --quiet '18,303p' "$source/PITCHME.md" > "$deck/.style-block.md"
```

Create `slides/<deck>/PITCHME.md` with this front matter, then the content of `.style-block.md`, then the title slide below. Delete `.style-block.md` afterwards.

```markdown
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
```

Title slide, placed after the style block:

```markdown
## <!--fit--> Reproducible Container Builds

<!-- markdownlint-disable MD026 -->

### with Nix on Google Cloud Build

<!--
[1 minute]

Welcome. This talk is about builds you can repeat, and how to check that they repeat.
-->
```

- [ ] **Step 7: Run the tests and see them pass**

```bash
npm test --prefix "$deck"
```

Expected: 4 tests pass.

- [ ] **Step 8: Commit**

```bash
rm "$deck/.style-block.md"
git add "$deck"
git commit --signoff --message "$(cat <<'EOF'
feat(slides): scaffold container builds deck

Add the Marp build setup, the deck front matter, a title slide, and
deck tests for the front matter, header links, placeholders, and build.

Assisted-by: Claude Code CLI ([Claude Sonnet 5.5](https://models.dev/models/anthropic/claude-sonnet-5-5/))
EOF
)"
```

---

### Task 2: Deck Content

**Files:**

- Modify: `slides/<deck>/PITCHME.md` (append after the title slide)
- Modify: `slides/<deck>/test/deck.test.mjs` (add one test)
- Create: `slides/<deck>/assets/qr-slides.svg`

**Interfaces:**

- Consumes: the deck from Task 1.
- Produces: 18 slides. Task 6 inserts one results slide before the takeaways slide.

- [ ] **Step 1: Write the failing slide count test**

Append to `deck.test.mjs`:

```javascript
function countSlides(text) {
  return text.replace(/^```[\s\S]*?^```/gm, "").split(/^---$/m).length;
}

test("deck has between 15 and 30 slides", () => {
  const count = countSlides(body);
  assert.ok(count >= 15 && count <= 30, `found ${count} slides`);
});
```

- [ ] **Step 2: Run it and see it fail**

```bash
npm test --prefix "$deck"
```

Expected: FAIL with "found 1 slides".

- [ ] **Step 3: Generate the QR code**

```bash
nix shell nixpkgs#qrencode --command qrencode --type SVG \
  --output "$deck/assets/qr-slides.svg" \
  "https://sheeeng.github.io/slides/reproducible-container-builds-with-nix-on-google-cloud-build/"
```

- [ ] **Step 4: Append the slides**

Append this to `PITCHME.md`. Each slide starts after a `---` line. Add `---` before every heading below.

````markdown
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
skopeo copy docker-archive:result \
  docker://REGION-docker.pkg.dev/PROJECT/REPOSITORY/hello-nix:demo
```

The step gets a token from the metadata server.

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
````

- [ ] **Step 5: Run the tests and see them pass**

```bash
npm test --prefix "$deck"
```

Expected: 5 tests pass.

- [ ] **Step 6: Check the rendering**

```bash
npm run --prefix "$deck" deck
```

Expected: `public/index.html` exists in the deck folder. Open it and page through all slides.

- [ ] **Step 7: Commit**

```bash
git add "$deck/PITCHME.md" "$deck/test/deck.test.mjs" "$deck/assets/qr-slides.svg"
git commit --signoff --message "$(cat <<'EOF'
feat(slides): add container builds talk slides

Add 17 slides that follow the talk from the Dockerfile problem to a
checked, published image, and a test for the slide count.

Assisted-by: Claude Code CLI ([Claude Sonnet 5.5](https://models.dev/models/anthropic/claude-sonnet-5-5/))
EOF
)"
```

---

### Task 3: Demo Image Flake

**Files:**

- Create: `slides/<deck>/demo/flake.nix`
- Create: `slides/<deck>/demo/flake.lock`

**Interfaces:**

- Produces: the flake output `.#image` for `x86_64-linux`, an image archive of `pkgs.hello`. Task 4 builds it.

- [ ] **Step 1: Write the flake**

Create `demo/flake.nix`:

```nix
{
  description = "Demo container image for the Reproducible Container Builds talk.";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
    in
    {
      packages.${system}.image = pkgs.dockerTools.buildLayeredImage {
        name = "hello-nix";
        tag = "demo";
        contents = [ pkgs.hello ];
        config.Cmd = [ "${pkgs.hello}/bin/hello" ];
      };

      packages.${system}.default = self.packages.${system}.image;
    };
}
```

- [ ] **Step 2: Lock the inputs**

```bash
nix flake lock "$deck/demo"
```

Expected: `demo/flake.lock` exists.

- [ ] **Step 3: Evaluate the image on the host**

The host may not build `x86_64-linux`, so evaluate only:

```bash
nix eval --raw "$deck/demo#packages.x86_64-linux.image.name"
```

Expected: the output contains `hello-nix`. If evaluation fails, fix the flake before you continue.

- [ ] **Step 4: Commit**

```bash
git add "$deck/demo/flake.nix" "$deck/demo/flake.lock"
git commit --signoff --message "$(cat <<'EOF'
feat(demo): add dockerTools image flake

Add a flake that builds a layered image of `hello` with
`pkgs.dockerTools`, and lock nixpkgs.

Assisted-by: Claude Code CLI ([Claude Sonnet 5.5](https://models.dev/models/anthropic/claude-sonnet-5-5/))
EOF
)"
```

---

### Task 4: Staged Pipeline and Runner

**Files:**

- Create: `slides/<deck>/demo/build-and-push.sh`
- Create: `slides/<deck>/demo/sync-cache.sh`
- Create: `slides/<deck>/demo/restore.sh`
- Create: `slides/<deck>/demo/cloudbuild.yaml`
- Create: `slides/<deck>/demo/run-test.sh`

**Interfaces:**

- Consumes: `.#image` from Task 3.
- Produces: log lines of the form `RESULT <name>=<value>`. The runner requires exactly these five: `RESULT sandbox=ok`, `RESULT rebuild=identical`, `RESULT push=ok`, `RESULT diff-ids=match`, `RESULT cache-roundtrip=ok`.
- Substitutions: `_BUCKET`, `_REGION`, `_REPOSITORY`. Steps read them as the environment variables `BUCKET`, `REGION`, `REPOSITORY`, and `PROJECT_ID`.

- [ ] **Step 1: Write stage 1**

Create `demo/build-and-push.sh`:

```sh
set -o errexit
set -o nounset

printf 'experimental-features = nix-command flakes\nsandbox = true\n' >> /etc/nix/nix.conf
nix --version
echo "RESULT sandbox=ok"

nix build .#image --no-link --print-out-paths > /workspace/out-path
image_path="$(cat /workspace/out-path)"

nix build .#image --rebuild --no-link
echo "RESULT rebuild=identical"

nix key generate-secret --key-name nix-talk-1 > /workspace/cache-key.sec
nix key convert-secret-to-public < /workspace/cache-key.sec > /workspace/cache-key.pub
nix copy --to "file:///workspace/cache?secret-key=/workspace/cache-key.sec" "$image_path"

destination="${REGION}-docker.pkg.dev/${PROJECT_ID}/${REPOSITORY}/hello-nix:demo"

nix shell --inputs-from . nixpkgs#curl nixpkgs#diffutils nixpkgs#jq nixpkgs#skopeo --command sh -c '
  set -o errexit
  token="$(curl --silent --header "Metadata-Flavor: Google" \
    http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token \
    | jq --raw-output .access_token)"
  skopeo --insecure-policy copy --dest-creds "oauth2accesstoken:${token}" \
    "docker-archive:'"$image_path"'" "docker://'"$destination"'"
  echo "RESULT push=ok"
  local_config="$(skopeo inspect --config "docker-archive:'"$image_path"'")"
  remote_config="$(skopeo inspect --config --creds "oauth2accesstoken:${token}" "docker://'"$destination"'")"
  printf "%s" "$local_config" | jq --exit-status --compact-output .rootfs.diff_ids > /tmp/local-ids
  printf "%s" "$remote_config" | jq --exit-status --compact-output .rootfs.diff_ids > /tmp/remote-ids
  diff /tmp/local-ids /tmp/remote-ids
  echo "RESULT diff-ids=match"
'
```

- [ ] **Step 2: Write stage 2**

Create `demo/sync-cache.sh`:

```sh
set -o errexit
set -o nounset

printf 'experimental-features = nix-command flakes\n' >> /etc/nix/nix.conf

nix shell --inputs-from . nixpkgs#google-cloud-sdk --command sh -c '
  set -o errexit
  gcloud storage rsync /workspace/cache "gs://'"$BUCKET"'/cache" --recursive
  rm -rf /workspace/cache
  gcloud storage rsync "gs://'"$BUCKET"'/cache" /workspace/cache --recursive
'
```

- [ ] **Step 3: Write stage 3**

Create `demo/restore.sh`:

```sh
set -o errexit
set -o nounset

printf 'experimental-features = nix-command flakes\nsandbox = true\n' >> /etc/nix/nix.conf

nix build .#image --no-link --print-out-paths --max-jobs 0 \
  --option substituters "file:///workspace/cache" \
  --option trusted-public-keys "$(cat /workspace/cache-key.pub)" \
  --option require-sigs true
echo "RESULT cache-roundtrip=ok"
```

- [ ] **Step 4: Write the pipeline**

Create `demo/cloudbuild.yaml`:

```yaml
substitutions:
  _BUCKET: ""
  _REGION: ""
  _REPOSITORY: ""
options:
  logging: CLOUD_LOGGING_ONLY
timeout: 1800s
steps:
  - id: build-and-push
    name: nixos/nix@sha256:c6d705b3a31501522d4492c4c136d785618a593ea0f30a6be1cbf3e5d8e0fc90
    entrypoint: sh
    args: ["build-and-push.sh"]
    env:
      - BUCKET=${_BUCKET}
      - PROJECT_ID=${PROJECT_ID}
      - REGION=${_REGION}
      - REPOSITORY=${_REPOSITORY}
  - id: sync-cache
    name: nixos/nix@sha256:c6d705b3a31501522d4492c4c136d785618a593ea0f30a6be1cbf3e5d8e0fc90
    entrypoint: sh
    args: ["sync-cache.sh"]
    env:
      - BUCKET=${_BUCKET}
  - id: restore
    name: nixos/nix@sha256:c6d705b3a31501522d4492c4c136d785618a593ea0f30a6be1cbf3e5d8e0fc90
    entrypoint: sh
    args: ["restore.sh"]
```

- [ ] **Step 5: Write the runner**

Create `demo/run-test.sh`:

```bash
#!/usr/bin/env bash
set -o errexit
set -o nounset
set -o pipefail

project="${GOOGLE_CLOUD_PROJECT:?Set GOOGLE_CLOUD_PROJECT.}"
region="${GOOGLE_CLOUD_REGION:?Set GOOGLE_CLOUD_REGION.}"
suffix="$(date +%s)-$$"
bucket="${project}-nix-talk-${suffix}"
repository="nix-talk-${suffix}"
directory="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
created_bucket=false
created_repository=false
build_id=""
build_finished=true

build_status_of() {
  gcloud builds describe "$1" --project "$project" --format 'value(status)' 2>/dev/null || echo UNKNOWN
}

wait_for_build() {
  local status failures=0
  while true; do
    status="$(build_status_of "$1")"
    case "$status" in
      PENDING | QUEUED | WORKING) failures=0 ;;
      UNKNOWN) failures=$((failures + 1)) ;;
      *) break ;;
    esac
    if ((failures >= 6)); then
      break
    fi
    sleep 10
  done
  echo "$status"
}

cleanup() {
  local final_status
  if [[ -n "$build_id" && "$build_finished" == false ]]; then
    echo "Cancelling build ${build_id} before deleting its resources."
    gcloud builds cancel "$build_id" --project "$project" --quiet || true
    final_status="$(wait_for_build "$build_id")"
    case "$final_status" in
      PENDING | QUEUED | WORKING | UNKNOWN)
        echo "Build ${build_id} may still run. Keeping repository ${repository} and bucket ${bucket}." >&2
        return
        ;;
    esac
  fi
  if [[ "$created_repository" == true ]]; then
    echo "Deleting repository ${repository}."
    gcloud artifacts repositories delete "$repository" \
      --project "$project" --location "$region" --quiet || true
  fi
  if [[ "$created_bucket" == true ]]; then
    echo "Deleting bucket ${bucket}."
    gcloud storage rm --recursive "gs://${bucket}" --project "$project" || true
  fi
}
trap cleanup EXIT

echo "Creating bucket ${bucket} and repository ${repository}."
gcloud storage buckets create "gs://${bucket}" \
  --project "$project" --location "$region" --uniform-bucket-level-access
created_bucket=true
gcloud artifacts repositories create "$repository" \
  --project "$project" --location "$region" --repository-format docker
created_repository=true

project_number="$(gcloud projects describe "$project" --format 'value(projectNumber)')"
member="serviceAccount:${project_number}-compute@developer.gserviceaccount.com"
gcloud storage buckets add-iam-policy-binding "gs://${bucket}" \
  --member "$member" --role roles/storage.objectAdmin
gcloud artifacts repositories add-iam-policy-binding "$repository" \
  --project "$project" --location "$region" \
  --member "$member" --role roles/artifactregistry.writer

status=0
build_id="$(gcloud builds submit "$directory" \
  --project "$project" \
  --config "${directory}/cloudbuild.yaml" \
  --gcs-source-staging-dir "gs://${bucket}/source" \
  --substitutions "_BUCKET=${bucket},_REGION=${region},_REPOSITORY=${repository}" \
  --async --format 'value(id)')"
echo "Submitted build ${build_id}."
build_finished=false

build_status="$(wait_for_build "$build_id")"
case "$build_status" in
  PENDING | QUEUED | WORKING | UNKNOWN) ;;
  *) build_finished=true ;;
esac
echo "Build ${build_id} finished with status ${build_status}."
[[ "$build_status" == SUCCESS ]] || status=1

log="$(gcloud builds log "$build_id" --project "$project")"
printf '%s\n' "$log"

for expected in sandbox=ok rebuild=identical push=ok diff-ids=match cache-roundtrip=ok; do
  if ! grep --quiet "RESULT ${expected}" <<<"$log"; then
    echo "Missing result: ${expected}" >&2
    status=1
  fi
done

exit "$status"
```

- [ ] **Step 6: Check the syntax**

```bash
chmod +x "$deck/demo/run-test.sh"
bash -n "$deck/demo/run-test.sh"
for script in build-and-push sync-cache restore; do sh -n "$deck/demo/$script.sh"; done
```

Expected: no output and exit status 0.

- [ ] **Step 7: Commit**

```bash
git add "$deck/demo"
git commit --signoff --message "$(cat <<'EOF'
test(demo): add staged cloud build pipeline

Add a three stage Cloud Build pipeline that checks the sandbox, a
rebuild, a signed cache round trip, a skopeo push, and a layer
comparison, and a runner that creates and deletes its resources.

Assisted-by: Claude Code CLI ([Claude Sonnet 5.5](https://models.dev/models/anthropic/claude-sonnet-5-5/))
EOF
)"
```

---

### Task 5: Continuous Integration Wiring

**Files:**

- Modify: `.github/workflows/github-pages.yml`

**Interfaces:**

- Consumes: the deck folder and its `npm test` script.

- [ ] **Step 1: Find every mention of an existing deck**

```bash
grep --line-number "reproducible-environments-docker-vs-nix" .github/workflows/github-pages.yml
```

Expected: hits in the matrix, the artifact download step, and possibly the public directory step. Mirror each hit for the new deck, with the new folder name, in alphabetical order. The new name sorts before `reproducible-environments-docker-vs-nix`.

- [ ] **Step 2: Add the matrix entry**

In `build-slides`, under `matrix.slide`, add before the `reproducible-environments-docker-vs-nix` entry:

```yaml
          - name: reproducible-container-builds-with-nix-on-google-cloud-build
```

- [ ] **Step 3: Add the test step**

In `build-slides`, add after the `Install Dependencies` step:

```yaml
      - name: Run Tests
        working-directory: slides/${{ matrix.slide.name }}
        run: npm test --if-present
```

- [ ] **Step 4: Add the deploy download step**

In `deploy`, add before the `reproducible-environments-docker-vs-nix` download step:

```yaml
      - uses: actions/download-artifact@v8.0.2
        with:
          name: slides-reproducible-container-builds-with-nix-on-google-cloud-build
          path: public/reproducible-container-builds-with-nix-on-google-cloud-build
```

- [ ] **Step 5: Check the workflow**

```bash
grep --count "reproducible-container-builds-with-nix-on-google-cloud-build" .github/workflows/github-pages.yml
```

Expected: at least 3. Also run any workflow linter that the repository configures. Report other files that list decks, such as `index.html` or `README.md`, and do not edit them.

- [ ] **Step 6: Commit**

```bash
git add .github/workflows/github-pages.yml
git commit --signoff --message "$(cat <<'EOF'
ci(workflows): build container builds deck

Add the deck to the slides matrix and the deploy job, and run `npm test`
for decks that define it.

Assisted-by: Claude Code CLI ([Claude Sonnet 5.5](https://models.dev/models/anthropic/claude-sonnet-5-5/))
EOF
)"
```

---

### Task 6: Test Runs and Measured Results

**Files:**

- Modify: `slides/<deck>/PITCHME.md` (insert one results slide before the takeaways slide)
- Modify: `docs/talk-proposal-reproducible-container-builds.md` (only if a claim fails)

**Interfaces:**

- Consumes: everything above.

- [ ] **Step 1: Stop and ask for approval**

The runner creates a bucket and an Artifact Registry repository in `cloud-nine-265718`, and it adds two IAM bindings, `roles/storage.objectAdmin` on the bucket and `roles/artifactregistry.writer` on the repository, for the default Compute service account. The bindings are limited to those resources and are deleted with them. The spec did not mention IAM, so ask the user to approve this before the run. Ask for the region too.

- [ ] **Step 2: Run the existing simple test again**

```bash
nix develop --command gcloud builds submit --no-source \
  --config slides/reproducible-container-builds-with-nix-on-google-cloud-build/demo/cloudbuild-sandbox-check.yaml --project cloud-nine-265718
```

If the file is not in the working tree, copy it from the session scratchpad first. Expected: build status SUCCESS.

- [ ] **Step 3: Run the deck tests**

```bash
npm test --prefix "$deck"
```

Expected: 5 tests pass.

- [ ] **Step 4: Run the full pipeline test**

```bash
GOOGLE_CLOUD_PROJECT=cloud-nine-265718 GOOGLE_CLOUD_REGION=<approved region> \
  nix develop --command "$deck/demo/run-test.sh"
```

Expected: five `RESULT` lines, exit status 0, and the cleanup lines at the end. Record the build ID, the duration, and every `RESULT` line.

If a stage fails, do not edit the script to hide the failure. Fix the cause if it is a script bug. If the claim is false, such as the cache or the `skopeo` push, change the abstract and the slide to match, and tell the user.

- [ ] **Step 5: Confirm cleanup**

```bash
nix develop --command gcloud artifacts repositories list --project cloud-nine-265718
nix develop --command gcloud storage buckets list --project cloud-nine-265718
```

Expected: no repository or bucket with the `nix-talk-` prefix. Delete leftovers by name.

- [ ] **Step 6: Add the results slide**

Insert before the `## Takeaways` slide, using only values from Step 4:

```markdown
---

## Measured Results

Build `BUILD_ID`, `DURATION`.

- Sandbox: `sandbox=ok`
- Rebuild: `rebuild=identical`
- Push: `push=ok`
- Layers: `diff-ids=match`
- Cache round trip: `cache-roundtrip=ok`

One builder, one image. Other builders can differ.
```

Replace `BUILD_ID` and `DURATION` with the recorded values. Replace a result value with the real outcome if it differs.

- [ ] **Step 7: Run the deck tests and commit**

```bash
npm test --prefix "$deck"
git add "$deck/PITCHME.md" docs/talk-proposal-reproducible-container-builds.md
git commit --signoff --message "$(cat <<'EOF'
docs(slides): add measured pipeline results

Add a results slide with values from the full pipeline run.

Assisted-by: Claude Code CLI ([Claude Sonnet 5.5](https://models.dev/models/anthropic/claude-sonnet-5-5/))
EOF
)"
```

[spec]: ../specs/2026-12-14-container-builds-talk-design.md
