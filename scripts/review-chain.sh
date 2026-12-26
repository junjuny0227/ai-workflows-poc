#!/usr/bin/env bash
# Sequential 2nd review: reviewers go one after another, each seeing the previous reviews;
# the author resolves once after the last one.
#
#   review-chain.sh pending <pr> <author> <reviewers>   -> reviewers still to go, in order
#   review-chain.sh start-next <pr> <author> <reviewers> -> dispatch the next reviewer's job
#                                                           (prints "none" when the chain is done)
#   review-chain.sh skip <pr> <reviewer>                  -> record that a reviewer was skipped
#
# State lives on the PR itself: the chain starts when the review:team label is added,
# a reviewer is done once they submitted a review after that, and skipped reviewers are
# marked by an <!-- ai-review-skipped:login --> comment. Needs GH_TOKEN with
# pull-requests: write and actions: write (workflow_dispatch is the one event GITHUB_TOKEN may start).
set -euo pipefail
cmd=$1 pr=$2
repo=$GITHUB_REPOSITORY

pending() {
  local author=$1 reviewers=$2 since finished skipped r
  since=$(gh api "repos/$repo/issues/$pr/events" --paginate \
    --jq '.[] | select(.event == "labeled" and .label.name == "review:team") | .created_at' | tail -1)
  [ -n "$since" ] || { echo "::error::review:team label not found on #$pr" >&2; exit 1; }
  finished=$(gh api "repos/$repo/pulls/$pr/reviews" --paginate \
    --jq ".[] | select(.submitted_at >= \"$since\") | .user.login" | sort -u)
  skipped=$(gh api "repos/$repo/issues/$pr/comments" --paginate --jq '.[].body' \
    | grep -o 'ai-review-skipped:[A-Za-z0-9-]*' | cut -d: -f2 | sort -u || true)
  for r in ${reviewers//,/ }; do
    [ "$r" = "$author" ] && continue
    grep -qx "$r" <<<"$finished" && continue
    grep -qx "$r" <<<"$skipped" && continue
    echo "$r"
  done
}

case "$cmd" in
  pending) pending "$3" "$4" ;;
  start-next)
    all=$(pending "$3" "$4"); next=${all%%$'\n'*}   # first line; no head(1), it breaks the pipe under pipefail
    if [ -z "$next" ]; then echo none; exit 0; fi
    # the request only shows who is up in the PR UI; the dispatch is what starts the job
    gh api -X POST "repos/$repo/pulls/$pr/requested_reviewers" -f "reviewers[]=$next" --silent || true
    gh workflow run ai.yml -R "$repo" -f job=review -f pr="$pr" -f owner="$3" -f reviewer="$next" >&2
    echo "$next" ;;
  skip)
    gh pr comment "$pr" -R "$repo" --body "<!-- ai-review-skipped:$3 -->
@$3 PC(runner)가 응답하지 않아 AI 리뷰 순서를 건너뛰었습니다. 직접 리뷰는 언제든 가능합니다." ;;
  *) echo "usage: $0 pending|start-next|skip ..." >&2; exit 2 ;;
esac
