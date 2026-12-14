#!/usr/bin/env bash
set -o errexit
set -o nounset
set -o pipefail

project="${GOOGLE_CLOUD_PROJECT:?Set GOOGLE_CLOUD_PROJECT.}"
region="${GOOGLE_CLOUD_REGION:?Set GOOGLE_CLOUD_REGION.}"
suffix="$(date +%s)"
bucket="${project}-nix-talk-${suffix}"
repository="nix-talk-${suffix}"
directory="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

cleanup() {
  echo "Deleting repository ${repository} and bucket ${bucket}."
  gcloud artifacts repositories delete "$repository" \
    --project "$project" --location "$region" --quiet || true
  gcloud storage rm --recursive "gs://${bucket}" --project "$project" || true
}
trap cleanup EXIT

echo "Creating bucket ${bucket} and repository ${repository}."
gcloud storage buckets create "gs://${bucket}" \
  --project "$project" --location "$region" --uniform-bucket-level-access
gcloud artifacts repositories create "$repository" \
  --project "$project" --location "$region" --repository-format docker

project_number="$(gcloud projects describe "$project" --format 'value(projectNumber)')"
member="serviceAccount:${project_number}-compute@developer.gserviceaccount.com"
gcloud storage buckets add-iam-policy-binding "gs://${bucket}" \
  --member "$member" --role roles/storage.objectAdmin
gcloud artifacts repositories add-iam-policy-binding "$repository" \
  --project "$project" --location "$region" \
  --member "$member" --role roles/artifactregistry.writer

status=0
gcloud builds submit "$directory" \
  --project "$project" \
  --config "${directory}/cloudbuild.yaml" \
  --gcs-source-staging-dir "gs://${bucket}/source" \
  --substitutions "_BUCKET=${bucket},_REGION=${region},_REPOSITORY=${repository}" \
  --suppress-logs || status=$?

build_id="$(gcloud builds list --project "$project" \
  --sort-by '~createTime' --limit 1 --format 'value(id)')"
log="$(gcloud builds log "$build_id" --project "$project")"
printf '%s\n' "$log"

for expected in sandbox=ok rebuild=identical push=ok diff-ids=match cache-roundtrip=ok; do
  if ! grep --quiet "RESULT ${expected}" <<<"$log"; then
    echo "Missing result: ${expected}" >&2
    status=1
  fi
done

exit "$status"
