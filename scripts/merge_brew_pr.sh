#!/usr/bin/env bash
# Merge only the bot PR produced by this run, never a newer revision of its branch.
set -euo pipefail
case "${1:-}" in
  automation/linux-casks|automation/mcp-bottles) branch=$1 ;;
  *) echo "Unexpected automation branch" >&2; exit 1 ;;
esac
[[ $PR_NUMBER =~ ^[1-9][0-9]*$ && $PR_HEAD =~ ^[0-9a-f]{40}$ && $EXPECTED_TREE =~ ^[0-9a-f]{40}$ ]]
repo="repos/$GITHUB_REPOSITORY"
pr="$repo/pulls/$PR_NUMBER"
gh api "$pr" | jq -e --arg branch "$branch" '
  .state == "open" and .draft == false and .user.login == "github-actions[bot]" and
  .head.repo.full_name == env.GITHUB_REPOSITORY and .head.ref == $branch and
  .head.sha == env.PR_HEAD and .base.ref == "master" and .base.sha == env.GITHUB_SHA
' >/dev/null || { echo "PR identity or base changed; refusing to merge" >&2; exit 1; }
tree=$(gh api "$repo/git/commits/$PR_HEAD" --jq '.tree.sha')
[[ $tree == "$EXPECTED_TREE" ]] || { echo "Unexpected PR contents" >&2; exit 1; }
base=$(gh api "$repo/git/ref/heads/master" --jq '.object.sha')
[[ $base == "$GITHUB_SHA" ]] || { echo "master advanced; rerun against the new base" >&2; exit 1; }
gh api --method PUT "$pr/merge" -f sha="$PR_HEAD" -f merge_method=squash |
  jq -e '.merged == true'
