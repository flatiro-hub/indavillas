#!/usr/bin/env bash
# Run once on the VPS: makes the access key this job pushes with, checks the tools, prints the public key.
# It does not publish or schedule anything. Safe to run again.
set -euo pipefail
cd "$(dirname "$0")/../.."
key=~/.ssh/indavillas_blog
mkdir -p -m 700 ~/.ssh
[ -f "$key" ] || ssh-keygen -q -t ed25519 -N "" -C "indavillas blog job on contabo" -f "$key"
# GitHub's own list of its server keys, so the first connection is not taken on trust.
curl -fsS https://api.github.com/meta | python3 -c "import json,sys; [print('github.com', k) for k in json.load(sys.stdin)['ssh_keys']]" > "${key}_known_hosts"
git remote set-url --push origin git@github.com:flatiro-hub/indavillas.git
git config core.sshCommand "ssh -i $key -o IdentitiesOnly=yes -o UserKnownHostsFile=${key}_known_hosts"
python3 -c "import PIL" 2>/dev/null || python3 -m pip install -q --user --break-system-packages pillow \
  || echo "STILL NEEDED: sudo apt install python3-pil"
for tool in flock timeout google-chrome claude; do command -v "$tool" >/dev/null || { echo "missing: $tool"; exit 1; }; done
python3 _v4/daily/daily.py selftest
echo "Add this line in GitHub (it is the public half, safe to share):"
cat "$key.pub"
