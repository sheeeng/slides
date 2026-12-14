# Reproducible Container Builds with Nix on Google Cloud Build

## Abstract

Dockerfiles describe build steps, not dependencies. A base image tag can point to different contents over time, and the image carries every package in it, whether the application needs it or not. Package installs without exact versions change between runs. Build tools such as `pip` and `apk` stay in the final image. When inputs are not pinned, two CI builds from the same commit can produce different images, and the pipeline does not say why.

Nix captures dependencies instead of steps. With a lock file, it pins every input, including the compiler and system libraries. It builds each package in a sandbox and puts only the runtime closure in the image. In this talk, reproducible means that the same pinned inputs describe the same build, and no version changes unless you update a pin. It does not guarantee identical output bytes. Embedded build dates, parallel nondeterminism, and CPU feature detection can still change the result, so you rebuild with `nix build --rebuild` and compare image digests instead of assuming they match.

This talk shows how to run Nix inside Google Cloud Build. The Nix sandbox works in a standard Cloud Build step. The talk covers building OCI images with `pkgs.dockerTools`, adding a custom Nix step to `cloudbuild.yaml`, and pushing images to Google Artifact Registry with `skopeo`. A fresh step starts with an empty Nix store, so it also covers serving a binary cache of signed store paths from Cloud Storage or a dedicated cache server. You will see how to rebuild an image, compare digests, and treat a mismatch as a signal to investigate. The talk also covers the setup problems in a new project: the Cloud Build API, the default service account, and the logs bucket.

## Learning Goals

- Explain why Dockerfiles capture build steps instead of dependencies, and which non-deterministic patterns result.
- Configure Google Cloud Build to run Nix with the sandbox enabled, alongside standard CI steps.
- Avoid first-run problems in a new Google Cloud project: the API, the default service account, and the logs bucket.
- Use `dockerTools` to generate minimal OCI containers that hold only the application and its dependencies.
- Speed up pipelines with a remote Nix cache in Google Cloud Storage.
- Publish Nix-built OCI images to Google Artifact Registry with `skopeo`.
- Verify reproducibility by rebuilding an image and comparing digests.

## Previous Knowledge

- Intermediate familiarity with container concepts such as OCI images, registries, layers, and Docker.
- Basic experience with CI/CD pipelines, for example Cloud Build or GitHub Actions.
- No prior experience with Nix is required. The talk covers core concepts with practical examples.

## Keywords

nix, nixos, gcp, google-cloud

## Technical Requirements

- Intermediate familiarity with container concepts such as OCI images, registries, layers, and Docker.
- Basic experience with CI/CD pipelines, for example Cloud Build or GitHub Actions.
- No prior experience with Nix is required. The talk covers core concepts with practical examples.
