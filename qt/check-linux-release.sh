#!/usr/bin/env bash
set -euo pipefail
[[ "$RELEASE_TAG" =~ ^qt-linux-6\.8\.3-[A-Za-z0-9][A-Za-z0-9._-]*$ ]]
git check-ref-format "refs/tags/$RELEASE_TAG"
[[ "$GITHUB_REF" == refs/heads/main ]]
main=$(gh api "repos/$GITHUB_REPOSITORY/git/ref/heads/main" --jq .object.sha)
[[ "$main" == "$GITHUB_SHA" ]]

check_absent() {
    local status
    status=$(curl --silent --show-error --output /dev/null --write-out '%{http_code}' \
        --oauth2-bearer "$GH_TOKEN" -H 'Accept: application/vnd.github+json' \
        "https://api.github.com/repos/$GITHUB_REPOSITORY/$1")
    if [[ "$status" != 404 ]]; then
        echo "Expected absent $1; API returned HTTP $status" >&2
        return 1
    fi
}
check_absent "git/ref/tags/$RELEASE_TAG"
check_absent "releases/tags/$RELEASE_TAG"
