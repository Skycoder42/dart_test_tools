#!/usr/bin/env bash
#
# Action pinner for the dart-test-tools-renovate-setup skill.
#
# Usage: pin-action.sh <action>@<ref> [<action>@<ref> ...]
#
# <action> is `owner/repo` or `owner/repo/path`. Prints one line per argument:
#
#   <action>@<sha> # <version>
#
# - A floating ref (`v7`, `v7.1`) resolves to the highest exact release tag below it
#   (`v7.4.2`). Only when the repository has no three-part tags there, a two-part tag
#   (`v6.8`) is used.
# - An exact tag (`v7.0.1`) resolves to the commit it points to (annotated tags are
#   peeled).
# - A commit SHA followed by a version comment (`<action>@<sha> # v7.0.1`, quoted as one
#   argument) is only verified: the tag must point to that commit.
# - A bare commit SHA gets the most specific tag that points to it.
# - Actions of `Skycoder42/dart_test_tools`, local actions (`./…`) and `docker://` images
#   are printed unchanged.
#
# Only `git ls-remote` is used, so no `gh` login is needed. Notes and warnings go to
# stderr. Exit code 0 when every argument was resolved, 1 if any failed, 2 on usage
# errors. A failed argument prints nothing on stdout.
#
set -euo pipefail

readonly SELF="${0##*/}"

note() {
	printf '%s: %s\n' "$SELF" "$*" >&2
}

# Prints "<sha> <tag>" for every tag of the repository, peeled to the commit.
list_tags() {
	local repo="$1"
	GIT_TERMINAL_PROMPT=0 git ls-remote --tags "https://github.com/$repo.git" | awk '
		{
			sha = $1
			tag = $2
			sub(/^refs\/tags\//, "", tag)
			if (tag ~ /\^\{\}$/) {
				sub(/\^\{\}$/, "", tag)
				peeled[tag] = sha
			} else if (!(tag in direct)) {
				direct[tag] = sha
			}
		}
		END {
			for (tag in direct) {
				print ((tag in peeled) ? peeled[tag] : direct[tag]), tag
			}
		}
	'
}

# Number of dot-separated parts of a version (`v7.0.1` -> 3).
parts() {
	local dots="${1//[^.]/}"
	echo $((${#dots} + 1))
}

# Picks the most specific tag (most parts, then highest) from the tag names on stdin.
most_specific() {
	local tag best='' best_parts=0 p
	while read -r tag; do
		p="$(parts "$tag")"
		if ((p > best_parts)); then
			best="$tag"
			best_parts="$p"
		elif ((p == best_parts)); then
			best="$(printf '%s\n%s\n' "$best" "$tag" | sort -V | tail -n 1)"
		fi
	done
	printf '%s' "$best"
}

pin() {
	local spec="$1"
	local comment=''
	if [[ "$spec" == *' # '* ]]; then
		comment="${spec#* # }"
		comment="${comment%%[[:space:]]*}"
		spec="${spec%% # *}"
	fi
	spec="${spec%"${spec##*[![:space:]]}"}"

	case "$spec" in
	./* | docker://* | Skycoder42/dart_test_tools/* | Skycoder42/dart_test_tools@*)
		note "$spec: skipped (local, docker or dart_test_tools)"
		if [ -n "$comment" ]; then
			echo "$spec # $comment"
		else
			echo "$spec"
		fi
		return 0
		;;
	esac

	if [[ "$spec" != *@* ]]; then
		note "$spec: missing @<ref>"
		return 1
	fi
	local action="${spec%@*}"
	local ref="${spec##*@}"
	local repo
	repo="$(cut -d/ -f1-2 <<<"$action")"
	if [[ ! "$repo" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]]; then
		note "$spec: not an <owner>/<repo>[/<path>] action"
		return 1
	fi

	local tags
	if ! tags="$(list_tags "$repo")" || [ -z "$tags" ]; then
		note "$spec: could not read the tags of https://github.com/$repo"
		return 1
	fi

	local sha version
	if [[ "$ref" =~ ^[0-9a-f]{40}$ ]]; then
		sha="$ref"
		if [ -n "$comment" ]; then
			version="$comment"
			if ! awk -v s="$sha" -v t="$version" '$1 == s && $2 == t { found = 1 } END { exit !found }' <<<"$tags"; then
				local actual
				actual="$(awk -v t="$version" '$2 == t { print $1 }' <<<"$tags")"
				note "$spec # $comment: tag $version points to ${actual:-nothing}, not to $sha"
				return 1
			fi
		else
			version="$(awk -v s="$sha" '$1 == s { print $2 }' <<<"$tags" | grep -E '^v?[0-9]+(\.[0-9]+)*$' | most_specific || true)"
			if [ -z "$version" ]; then
				note "$spec: no release tag points to this commit; pick a version and pin that instead"
				return 1
			fi
		fi
	else
		local ref_sha
		ref_sha="$(awk -v t="$ref" '$2 == t { print $1 }' <<<"$tags")"
		if [ -z "$ref_sha" ]; then
			note "$spec: $ref is not a tag of $repo (a branch cannot be pinned to a version)"
			return 1
		fi
		if [[ ! "$ref" =~ ^v?[0-9]+(\.[0-9]+)*$ ]]; then
			note "$spec: $ref is not a version tag"
			return 1
		fi
		local escaped="${ref//./\\.}"
		local candidates
		candidates="$(awk '{ print $2 }' <<<"$tags" | grep -E "^$escaped(\.[0-9]+)*$" || true)"
		local exact
		exact="$(grep -E '^v?[0-9]+\.[0-9]+\.[0-9]+$' <<<"$candidates" | sort -V | tail -n 1 || true)"
		if [ -n "$exact" ]; then
			version="$exact"
		else
			version="$(most_specific <<<"$candidates")"
		fi
		sha="$(awk -v t="$version" '$2 == t { print $1 }' <<<"$tags")"
		if [ "$version" != "$ref" ] && [ "$sha" != "$ref_sha" ]; then
			note "warning: $spec: $ref points to $ref_sha, which is not $version; pinning $version ($sha) changes the code that runs"
		fi
	fi

	echo "$action@$sha # $version"
}

if [ "$#" -eq 0 ] || [ "$1" = '-h' ] || [ "$1" = '--help' ]; then
	sed -n '3,25p' "$0" | sed 's/^# \{0,1\}//' >&2
	exit 2
fi

failed=0
for arg in "$@"; do
	pin "$arg" || failed=1
done
exit "$failed"
