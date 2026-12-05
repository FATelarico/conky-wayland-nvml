#!/usr/bin/env bash
# Build and sign a static Debian APT archive from explicitly approved releases.
set -euo pipefail
export LC_ALL=C

root_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
manifest="$root_dir/packaging/apt-releases.txt"
repo=${GITHUB_REPOSITORY:-FATelarico/conky-wayland-nvml}
package=conky-wayland-nvml
suite=testing
arch=amd64

fail() { printf 'Error: %s\n' "$*" >&2; exit 1; }
usage() { printf 'Usage: %s {build|sign} SITE_DIR\n' "$0"; }
require_tools() {
    local tool
    for tool in "$@"; do
        command -v "$tool" >/dev/null 2>&1 || fail "Required tool not found: $tool"
    done
}

build_archive() (
    require_tools gh dpkg-deb sha256sum apt-ftparchive gzip date cmp dpkg
    [[ -f $manifest ]] || fail "Missing manifest: $manifest"
    [[ ! -e $site_dir && ! -L $site_dir ]] || fail "Output already exists: $site_dir"
    mkdir -p -- "$site_dir/apt"
    apt_dir=$(cd -- "$site_dir/apt" && pwd -P)
    pool="$apt_dir/pool/main/c/$package"
    index="$apt_dir/dists/$suite/main/binary-$arch"
    mkdir -p -- "$pool" "$index"

    work=$(mktemp -d)
    trap 'rm -rf -- "$work"' EXIT
    count=
    latest_version=''
    while read -r tag version digest extra || [[ -n ${tag:-} ]]; do
        [[ -z $tag || $tag == \#* ]] && continue
        [[ -z $extra ]] || fail "Unexpected manifest fields: $tag"
        [[ $version =~ ^([0-9]+\.[0-9]+\.[0-9]+)-[1-9][0-9]*\+wayland\.nvml([1-9][0-9]*)$ ]] ||
            fail "Invalid stable Debian package version: $version"
        expected_tag="v${BASH_REMATCH[1]}-wayland-nvml${BASH_REMATCH[2]}"
        [[ $tag == "$expected_tag" ]] || fail "Tag does not match package version: $tag"
        [[ $digest =~ ^[0-9a-f]{64}$ ]] || fail "Invalid SHA-256 for $tag"
        filename="${package}_${version}_${arch}.deb"
        [[ ! -e $pool/$filename ]] || fail "Duplicate manifest package: $filename"

        stable=$(gh release view "$tag" --repo "$repo" \
            --json isDraft,isPrerelease --jq '.isDraft == false and .isPrerelease == false')
        [[ $stable == true ]] || fail "Release is not published and stable: $tag"
        stage="$work/$tag"
        mkdir -- "$stage"
        gh release download "$tag" --repo "$repo" --dir "$stage" \
            --pattern "$filename" --pattern "$filename.sha256"
        [[ -f $stage/$filename && -f $stage/$filename.sha256 ]] ||
            fail "Missing package or checksum asset: $tag"
        cmp -s "$stage/$filename.sha256" <(printf '%s  %s\n' "$digest" "$filename") ||
            fail "Release checksum does not match the approved manifest: $tag"
        (cd -- "$stage" && printf '%s  %s\n' "$digest" "$filename" | sha256sum --strict -c -)
        [[ $(dpkg-deb -f "$stage/$filename" Package) == "$package" ]] || fail "Unexpected package name: $tag"
        [[ $(dpkg-deb -f "$stage/$filename" Version) == "$version" ]] || fail "Unexpected package version: $tag"
        [[ $(dpkg-deb -f "$stage/$filename" Architecture) == "$arch" ]] || fail "Unexpected architecture: $tag"
        install -m 0644 -- "$stage/$filename" "$pool/$filename"
        if [[ -z $latest_version ]] ||
        dpkg --compare-versions "$version" gt "$latest_version"; then
            latest_version="$version"
        fi
        ((count += 1))
    done < "$manifest"
    ((count > 0)) || fail 'No approved packages in manifest.'

    # Relative paths in Packages must be relative to the APT archive root.
    (
        cd -- "$apt_dir"
        apt-ftparchive packages pool > "$index/Packages"
        [[ -s $index/Packages ]] || fail 'Empty Packages index.'
        gzip -n -9 -c "$index/Packages" > "$index/Packages.gz"
        # Generate outside the dists tree so Release cannot hash itself.
        apt-ftparchive \
            -o 'APT::FTPArchive::Release::Origin=Conky Wayland NVML' \
            -o "APT::FTPArchive::Release::ValidTime=$((30 * 24 * 60 * 60))" \
            -o "APT::FTPArchive::Release::Suite=$suite" \
            -o "APT::FTPArchive::Release::Codename=$suite" \
            -o "APT::FTPArchive::Release::Architectures=$arch" \
            -o 'APT::FTPArchive::Release::Components=main' \
            -o 'APT::FTPArchive::Release::Description=Unofficial Conky packages for Debian Testing' \
            -o "APT::FTPArchive::Release::Valid-Until=$(date -u -d '+30 days' -R)" \
            release "dists/$suite" > "$work/Release"
        grep -q '^Valid-Until:' "$work/Release" || fail 'Release metadata lacks expiry.'
        install -m 0644 "$work/Release" "dists/$suite/Release"
    )
    # Generate a dynamic Shields.io badge for the latest APT package.
    cat > "$apt_dir/badge.json" <<JSON
{
  "schemaVersion": 1,
  "label": "apt",
  "message": "$latest_version",
  "color": "A81D33",
  "namedLogo": "debian"
}
JSON
    cat > "$site_dir/index.html" <<'HTML'
<!doctype html>
<html lang="en"><meta charset="utf-8"><title>Conky Wayland NVML APT archive</title>
<h1>Conky Wayland NVML APT archive</h1>
<p>Unofficial packages for Debian Testing, amd64.</p>
<p>See the <a href="https://github.com/FATelarico/conky-wayland-nvml#readme">project README</a> for installation instructions and the trusted signing key fingerprint.</p>
<p><a href="apt/conky-wayland-nvml.asc">Public archive signing key</a> | <a href="apt/dists/testing/InRelease">Signed archive metadata</a></p>
</html>
HTML
    printf 'Prepared archive with %s package(s).\n' "$count"
)

sign_archive() (
    require_tools gpg gpgv gpgconf
    : "${APT_GPG_PRIVATE_KEY:?Missing private signing key}"
    : "${APT_GPG_PASSPHRASE:?Missing signing key passphrase}"
    : "${APT_GPG_FINGERPRINT:?Missing signing key fingerprint}"
    fingerprint=${APT_GPG_FINGERPRINT^^}
    [[ $fingerprint =~ ^[A-F0-9]{40}$ ]] || fail 'Expected a full OpenPGP v4 fingerprint.'
    apt_dir="$site_dir/apt"
    release_dir="$apt_dir/dists/$suite"
    [[ -s $release_dir/Release ]] || fail 'Build the archive before signing.'
    export GNUPGHOME
    GNUPGHOME=$(mktemp -d)
    chmod 0700 "$GNUPGHOME"
    trap 'gpgconf --kill all >/dev/null 2>&1 || true; rm -rf -- "$GNUPGHOME"' EXIT
    printf '%s\n' "$APT_GPG_PRIVATE_KEY" | gpg --batch --import
    unset APT_GPG_PRIVATE_KEY
    actual=$(gpg --batch --with-colons --list-secret-keys "$fingerprint" |
        awk -F: '$1 == "fpr" && !found { print $10; found=1 }')
    [[ $actual == "$fingerprint" ]] || fail 'Signing key fingerprint mismatch.'

    gpg --batch --yes --pinentry-mode loopback --passphrase-fd 0 \
        --local-user "$fingerprint" --armor --clearsign \
        --output "$release_dir/InRelease" "$release_dir/Release" <<< "$APT_GPG_PASSPHRASE"
    gpg --batch --yes --pinentry-mode loopback --passphrase-fd 0 \
        --local-user "$fingerprint" --armor --detach-sign \
        --output "$release_dir/Release.gpg" "$release_dir/Release" <<< "$APT_GPG_PASSPHRASE"
    unset APT_GPG_PASSPHRASE
    gpg --batch --export-options export-minimal --armor --export "$fingerprint" > "$apt_dir/$package.asc"
    gpg --batch --export "$fingerprint" > "$GNUPGHOME/verify.gpg"
    [[ -s $apt_dir/$package.asc && -s $GNUPGHOME/verify.gpg ]] || fail 'Public key export failed.'
    gpgv --keyring "$GNUPGHOME/verify.gpg" "$release_dir/InRelease"
    gpgv --keyring "$GNUPGHOME/verify.gpg" "$release_dir/Release.gpg" "$release_dir/Release"
    printf 'Signed archive with key %s.\n' "$fingerprint"
)

if [[ ${1:-} == --help || ${1:-} == -h ]]; then
    usage
    exit 0
fi
[[ $# -eq 2 ]] || { usage >&2; exit 1; }
site_dir=$2
[[ -n $site_dir ]] || fail 'SITE_DIR cannot be empty.'
case $1 in
    build) build_archive ;;
    sign) sign_archive ;;
    *) usage >&2; exit 1 ;;
esac
