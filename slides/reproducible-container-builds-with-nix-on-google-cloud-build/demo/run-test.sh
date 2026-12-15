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
