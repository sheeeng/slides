set -o errexit
set -o nounset

printf 'experimental-features = nix-command flakes\n' >> /etc/nix/nix.conf

nix shell --inputs-from . nixpkgs#google-cloud-sdk --command sh -c '
  set -o errexit
  gcloud storage rsync /workspace/cache "gs://'"$BUCKET"'/cache" --recursive
  rm -rf /workspace/cache
  gcloud storage rsync "gs://'"$BUCKET"'/cache" /workspace/cache --recursive
'
