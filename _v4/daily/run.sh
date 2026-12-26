#!/usr/bin/env bash
# Writes, checks and publishes one blog article. Runs from cron on the VPS, in a clone used for nothing else:
# it throws away local changes there. DRY_RUN=1 stops before the commit.
set -euo pipefail
export TZ=Asia/Makassar
export BLOG_DATE="${BLOG_DATE:-$(date +%F)}"
cd "$(dirname "$0")/../.."
exec 9>.git/daily-blog.lock
flock -n 9 || { echo "already running"; exit 0; }
echo "=== $(date '+%F %T')"

if [ -z "${DRY_RUN:-}" ]; then
  git fetch -q origin main
  git checkout -q main
  git reset -q --hard origin/main
else
  git reset -q --hard
fi
git clean -qfd
job="python3 _v4/daily/daily.py"
$job mtimes
slug=$($job pick)
[ -n "$slug" ] || { echo "today's article is out, or no topics are left"; exit 0; }
echo "topic: $slug"

# No Bash, and edits only inside this folder: web pages it reads cannot make it run anything.
ask() { timeout 60m claude -p "$1" --permission-mode acceptEdits --allowedTools "WebSearch,WebFetch" --disallowedTools "Bash,Task,Agent" 9>&-; }
ask "$($job prompt write)"
$job check
review=$(ask "$($job prompt review)")
echo "$review"
[ "$(tail -n 1 <<<"$review")" = "VERDICT: PASS" ] || { echo "not published: review failed"; exit 1; }
$job check
python3 _v4/blog.py --og
$job guard
[ -z "${DRY_RUN:-}" ] || { echo "dry run: not published"; exit 0; }

git add -A
git -c user.name="IndaVillas daily blog" -c user.email="rigasnameji@users.noreply.github.com" commit -q -m "Blog: $slug (daily job)"
git push -q origin main
echo "published: https://indavillas.com/blog/$slug/"
