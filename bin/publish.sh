#!/bin/bash
#
# Publish @epure/text, @epure/editor and @radif/editor to the local
# registry. The three move together under one version, a beta counter
# `0.1.0-beta.N` raised on every publish. The version stays in each
# package.json, so what was published is what is committed.
#
# This is temporary. @radif/editor moves to radif once it is stable, and
# publishes with radif then. A release of one package to npm goes through
# its own bin/publish.sh (see CONTRIBUTING.md); this script makes the local
# betas of the three packages together.
#
# Each tarball carries ReScript sources and no compiled output: the app that
# installs it compiles it. That is also why nothing is built here. A
# package's own build compiles its dev sources (the croquis, the steps), and
# a broken croquis must not stop a publish the app would compile fine.
# Epuremethod's bin/dev-publish proves the tarballs by compiling them in a
# scaffold.
#
# radif and the app's React stack are peers of @radif/editor: the app holds
# one copy of each, and ReScript refuses a package it finds twice.

set -e

cd "$(dirname "$0")/.."

PACKAGES="packages/editor packages/tilia packages/radif"

# The registry is whatever npm is configured to use. Nothing here pins one.
REGISTRY=$(npm config get registry)
REGISTRY=${REGISTRY%/}

# The names are placeholders: nothing publishes to a public registry.
case "$REGISTRY" in
"" | *registry.npmjs.org*)
  echo "npm's registry is '$REGISTRY'."
  echo "Nothing here publishes to a public registry."
  echo "Point npm at the local one — registry=http://localhost:4873 in ~/.npmrc."
  exit 1
  ;;
esac

if ! npm ping --registry "$REGISTRY" >/dev/null 2>&1; then
  echo "npm cannot reach $REGISTRY. Run radif's bin/registry.sh first."
  exit 1
fi

# Verdaccio never reads the token; npm refuses to publish without one.
NPMRC=$(mktemp)
trap 'rm -f "$NPMRC"' EXIT
printf '//%s/:_authToken="local"\n' "${REGISTRY#*://}" >"$NPMRC"
export NPM_CONFIG_USERCONFIG=$NPMRC

VERSION=$(node -p '
  const at = require("./packages/editor/package.json").version
  const beta = at.match(/^(.*)-beta\.(\d+)$/)
  const [major, minor, patch] = at.split("-")[0].split(".").map(Number)
  beta ? `${beta[1]}-beta.${Number(beta[2]) + 1}` : `${major}.${minor}.${patch + 1}-beta.1`
')

# Every package is stamped before any is packed: pnpm rewrites a
# `workspace:^` dependency to the version the sibling carries when the
# tarball is built.
for package in $PACKAGES; do
  (cd "$package" && npm --no-git-tag-version version "$VERSION" >/dev/null)
done

# In dependency order, so a consumer never sees a package whose sibling is
# missing.
for package in $PACKAGES; do
  (cd "$package" && pnpm publish --tag beta --access public --no-git-checks --registry "$REGISTRY")
done

# `latest` too, while every version is a prerelease. See radif's
# bin/publish.sh for why.
for package in $PACKAGES; do
  name=$(node -p "require('./$package/package.json').name")
  npm dist-tag add "$name@$VERSION" latest --registry "$REGISTRY"
done

echo
echo "Published $VERSION to $REGISTRY"
