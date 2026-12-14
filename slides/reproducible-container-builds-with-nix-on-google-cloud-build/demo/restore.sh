set -o errexit
set -o nounset

printf 'experimental-features = nix-command flakes\nsandbox = true\n' >> /etc/nix/nix.conf

nix build .#image --no-link --print-out-paths --max-jobs 0 \
  --option substituters "file:///workspace/cache" \
  --option trusted-public-keys "$(cat /workspace/cache-key.pub)" \
  --option require-sigs true
echo "RESULT cache-roundtrip=ok"
