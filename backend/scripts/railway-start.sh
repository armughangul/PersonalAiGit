#!/bin/sh
set -eu

case "${NODE_ENV:-}" in
  production|staging) ;;
  *) echo "Set NODE_ENV to production or staging for the API container." >&2; exit 1 ;;
esac

# Reject missing credentials before applying any database changes.
node -e 'require("./dist/src/common/env.js").environment()'
npm run migrate
npm run seed
exec node dist/src/main.js
