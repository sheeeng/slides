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
