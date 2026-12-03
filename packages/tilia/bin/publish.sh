#!/bin/bash
# @epure/editor releases on its own schedule: `pnpm pub`, `pnpm beta` or `pnpm canary`.
# The steps are in bin/publish-package.sh, shared by the packages.
cd "$(dirname "$0")/.."
TAG_PREFIX=editor-v TITLE=@epure/editor exec ../../bin/publish-package.sh "$@"
