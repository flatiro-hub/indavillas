#!/usr/bin/env bash
# Writes, checks and publishes one blog article. Runs on the VPS, in a clone used for nothing else:
# it throws away local changes there. DRY_RUN=1 stops before the commit.
# PUSH_TO=blog-test sends the finished article to that branch for a look, not to the live site.
set -euo pipefail
export TZ=Asia/Makassar
export BLOG_DATE="${BLOG_DATE:-$(date +%F)}"
to="${PUSH_TO:-main}"
base="${BASE:-main}"      # the branch to start from; only for testing changes to the job itself
cd "$(dirname "$0")/../.."
exec 9>.git/daily-blog.lock
flock -n 9 || { echo "already running"; exit 0; }
echo "=== $(date '+%F %T')"

git fetch -q origin "+refs/heads/$base:refs/remotes/origin/$base" "+refs/heads/blog-covers:refs/remotes/origin/blog-covers"
git reset -q --hard
git clean -qfd
git checkout -q -B daily "origin/$base"
job="python3 _v4/daily/daily.py"
$job mtimes
$job cover
slug=$($job pick)
[ -n "$slug" ] || { echo "nothing to do: today's article is out, or no topic has a cover"; exit 0; }
echo "topic: $slug"

# No Bash, and edits only inside this folder: web pages it reads cannot make it run anything.
ask() { timeout 60m claude -p "$1" --permission-mode acceptEdits --allowedTools "WebSearch,WebFetch" --disallowedTools "Bash,Task,Agent" 9>&-; }
ask "$($job prompt write)" | tail -n 5

passed=
for round in 1 2 3; do
  $job shots || true
  if ! why=$($job check 2>&1); then
    echo "round $round, rules not met:"; echo "$why"
  else
    why=$(ask "$($job prompt review)")
    echo "round $round, review:"; tail -n 25 <<<"$why"
    # The review may edit the article, so the rules are checked again before it counts.
    if [ "$(tail -n 1 <<<"$why")" = "VERDICT: PASS" ] && why=$($job check 2>&1); then passed=1; break; fi
  fi
  [ "$round" = 3 ] || ask "$($job prompt fix)
$why" | tail -n 5
done
[ -n "$passed" ] || { echo "not published: $slug did not pass"; exit 1; }

python3 _v4/blog.py --og
$job guard
[ -z "${DRY_RUN:-}" ] || { echo "dry run: not published"; exit 0; }

git add -A
git -c user.name="IndaVillas daily blog" -c user.email="rigasnameji@users.noreply.github.com" commit -q -m "Blog: $slug (daily job)"
git push -q origin "HEAD:refs/heads/$to"
echo "pushed to $to: $slug"
