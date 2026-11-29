#!/usr/bin/env bash
# Publish a folder of sndstation SD card images as a GitHub release on this
# repo, for /download/ to list.
#
#   tools/publish-images.sh <version> <folder> [--beta] [--draft]
#   tools/publish-images.sh 0.19.1 ~/Downloads/sndstation/v0.19.1 --beta
#
# The folder holds sndstation-<KEY>-<version>.img.xz, one per family. A
# SHA256SUMS file is written next to them and uploaded too.
#
# --beta marks the release as a prerelease; /download/ still lists it.
# --draft uploads everything but publishes nothing: check it on GitHub,
# then press Publish there. If the release exists, files are re-uploaded.
#
# Why releases: GitHub refuses files over 100 MB in a repo, and an image is
# about 535 MB. A release file can be up to 2 GiB and doesn't count toward
# the repo's size or the Pages site's 1 GB. The repo is public, so anyone
# can download these files without signing in.
#
# /download/ lists the newest release that isn't a draft. It reads <KEY>
# from each file name and looks it up in FAMILIES in download/index.html
# (H700, RK3326, A133-Brick, A133-SmartPro). An image with a new key is
# still listed under its file name; add a FAMILIES row to name it.
#
# To take a version down, delete the release on GitHub, then the tag:
#   git push origin :refs/tags/v<version>
set -euo pipefail

repo="sndstation/sndstation.github.io"

usage() { sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
[ $# -ge 2 ] || usage

version="${1#v}"
dir="$2"
shift 2
flags=()
for arg in "$@"; do
  case "$arg" in
    --beta)  flags+=(--prerelease) ;;
    --draft) flags+=(--draft) ;;
    *) usage ;;
  esac
done

tag="v$version"
[ -d "$dir" ] || { echo "no such folder: $dir" >&2; exit 1; }

shopt -s nullglob
images=("$dir"/sndstation-*-"$version".img.xz)
[ ${#images[@]} -gt 0 ] || { echo "no sndstation-*-$version.img.xz in $dir" >&2; exit 1; }

# GitHub refuses release files of 2 GiB or more.
for f in "${images[@]}"; do
  bytes=$(wc -c < "$f" | tr -d ' ')
  if [ "$bytes" -ge 2147483648 ]; then
    echo "$(basename "$f") is over GitHub's 2 GiB per-file limit" >&2
    exit 1
  fi
done

if command -v sha256sum >/dev/null; then sum=(sha256sum); else sum=(shasum -a 256); fi
names=()
for f in "${images[@]}"; do names+=("$(basename "$f")"); done
( cd "$dir" && "${sum[@]}" "${names[@]}" ) > "$dir/SHA256SUMS"
echo "wrote $dir/SHA256SUMS"

if gh release view "$tag" -R "$repo" >/dev/null 2>&1; then
  echo "$tag already exists on $repo; uploading files to it (existing ones are replaced)"
  gh release upload "$tag" -R "$repo" --clobber "${images[@]}" "$dir/SHA256SUMS"
else
  gh release create "$tag" -R "$repo" \
    --title "sndstation $version" \
    --notes "SD card images for sndstation $version. Pick yours at https://sndstation.github.io/download/." \
    ${flags[@]+"${flags[@]}"} \
    "${images[@]}" "$dir/SHA256SUMS"
fi

echo "done: https://github.com/$repo/releases/tag/$tag"
