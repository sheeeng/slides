# Container Builds Talk Design

## Goal

Create a Marp deck for the talk "Reproducible Container Builds with Nix on
Google Cloud Build" at [DevLand 2027][devland-agenda]. Create a full test
that checks every technical claim in the abstract. Run the test and put only
real results on the slides.

The talk proposal is in
[talk-proposal-reproducible-container-builds.md][proposal].

## Scope

In scope:

- A new deck that follows the existing deck pattern.
- A pipeline test that runs on Google Cloud Build.
- Deck tests that run with Node.js.
- Continuous integration wiring for the deck and its tests.

Out of scope:

- An entry in `talks.toml`. The entry needs a city and coordinates, and the
  venue location is not known.
- Changes to other decks.

## Layout

The new folder is
`slides/reproducible-container-builds-with-nix-on-google-cloud-build/`.

| Path | Purpose |
| --- | --- |
| `PITCHME.md` | The Marp deck. |
| `package.json`, `package-lock.json` | Build scripts and dependencies, copied from an existing deck. |
| `marp.config.mjs` | Marp configuration, copied from an existing deck. |
| `themes/` | Theme files, copied from an existing deck. |
| `assets/` | Nix wallpaper, snowflake images, and QR codes. |
| `demo/flake.nix`, `demo/flake.lock` | The container image definition with pinned inputs. |
| `demo/cloudbuild.yaml` | The staged pipeline. |
| `demo/run-test.sh` | The pipeline test runner. |
| `test/` | The deck tests. |

The deck front matter uses the same keys as the other decks: the `uncover`
theme, the Nix wallpaper, the `__GIT_SHA__` footer, and pagination. The header
links to the deck URL and to the DevLand 2027 agenda.

## Continuous Integration

- Add the deck to the `build-slides` matrix in
  `.github/workflows/github-pages.yml`.
- Add a matching artifact download step to the `deploy` job.
- Add a test step with `npm test --if-present`, so decks without tests are not
  affected.

## Deck Content

The deck has 14 sections and about 20 slides for a 45 minute session. Some
sections use more than one slide.

1. Title and speaker.
2. The Dockerfile problem: drift, floating tags, and build tools in the final
   image. The slide credits [Wagner][wagner].
3. What Nix changes: it captures dependencies instead of steps.
4. What reproducible means here: pinned inputs, not identical bytes. The slide
   credits [Zakaria][zakaria].
5. `pkgs.dockerTools`.
6. A Nix step in `cloudbuild.yaml`.
7. The sandbox test and its result.
8. Setup problems in a new project: the API, the service account, and the logs
   bucket.
9. The binary cache in Cloud Storage.
10. Pushing with `skopeo`.
11. Rebuild and compare digests.
12. What can still differ.
13. Takeaways.
14. Resources and QR code.

Every number or result on a slide comes from a test run. A slide that has no
test result states the claim as a plan, not as a fact.

## Pipeline Test

`demo/run-test.sh` reads `GOOGLE_CLOUD_PROJECT` and has no default project.
The script:

1. Creates an Artifact Registry repository and a bucket with a unique name.
2. Submits `demo/cloudbuild.yaml` with the names as substitutions.
3. Deletes the repository and the bucket on exit, also when the build fails.
4. Exits with a non-zero status when any stage fails.

`demo/cloudbuild.yaml` has these stages:

1. Check the sandbox: `nix-build --option sandbox true`, then `--check`.
2. Build the container image with `pkgs.dockerTools`.
3. Rebuild with `nix build --rebuild` and compare the image digests.
4. Write the store paths to a file based binary cache, copy it to the bucket
   with `gcloud storage rsync`, copy it back, and build with that cache.
5. Push the image to Artifact Registry with `skopeo`.
6. Read the digest from the registry and compare it with the local digest.

The builder image is pinned by digest. nixpkgs is pinned by `flake.lock`. The
step sets `logging: CLOUD_LOGGING_ONLY`, because the default service account in
a new project cannot write to the default logs bucket.

The cache uses a file based binary cache. The native `s3://` route needs HMAC
keys, which adds setup that the talk should not require.

## Deck Tests

`test/` uses `node --test`. The tests check that:

- The deck builds to `public/index.html`.
- The front matter has the required keys.
- The slide count is between 15 and 30.
- No placeholder text and no em dash remains.
- The header contains the deck URL and the DevLand 2027 link.

## Test Runs

After the build, run the existing simple test again. Then run the full
pipeline test and the deck tests. Report each result as it is, including
failures.

## Risks

- The pipeline test creates resources in the project `cloud-nine-265718`, and
  they may incur small charges. The runner deletes them on exit. A killed
  runner can leave them behind, so the runner prints the names it created.
- The runner adds two IAM bindings, `roles/storage.objectAdmin` on the
  bucket and `roles/artifactregistry.writer` on the repository, for the
  default Compute service account. Both are deleted with their resources.
  Ask the user before the first run.
- The Cloud Storage cache and the `skopeo` push are untested. A failure there
  changes the abstract, not only the slides.
- A matching digest in two rebuilds on one builder does not prove that other
  builders produce the same digest.

[devland-agenda]: https://my.doag.org/events/devland/2027/agenda/#agendaId.9384#eventDay.1804201200.
[proposal]: ../../talk-proposal-reproducible-container-builds.md
[wagner]: https://thewagner.net/blog/2021/02/25/building-container-images-with-nix/
[zakaria]: https://fzakaria.com/2026/07/30/the-nix-sandbox-is-a-hidden-input
