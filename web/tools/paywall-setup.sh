#!/bin/bash
# The paywall's one-time setup, run by Zé from web/ with his Cloudflare login (it creates things in his account):
#   bash tools/paywall-setup.sh            database + session secret + email key
#   bash tools/paywall-setup.sh paddle     the Paddle notification secret (after the Paddle account exists)
#   bash tools/paywall-setup.sh apple FILE.p8 KEYID ISSUERID   the In-App Purchase key for the iPhone pack gate
#   bash tools/paywall-setup.sh pack       turn on the pack's R2 binding (after tools/media-pack/upload.sh)
#   bash tools/paywall-setup.sh play KEY.json   the Google Play service account key for the Android app (tools/paywall/play.js)
# Safe to run again: it never deletes anything, and an existing database or secret is kept.
# It does NOT deploy and does NOT switch the paywall on (PAYWALL stays "off" in wrangler.toml).
set -e
cd "$(dirname "$0")/.."
NAME=headliner-db

secret_exists() { wrangler secret list --config wrangler.toml 2>/dev/null | grep -q "\"name\": \"$1\""; }

if [ "$1" = "apple" ]; then
  # The In-App Purchase key from App Store Connect (Users and Access > Integrations > In-App Purchase): the .p8 file, its Key ID and the Issuer ID.
  [ -f "$2" ] && [ -n "$3" ] && [ -n "$4" ] || { echo "Usage: bash tools/paywall-setup.sh apple /path/to/AuthKey_XXXX.p8 KEY_ID ISSUER_ID"; exit 1; }
  wrangler secret put APPSTORE_KEY_P8 --config wrangler.toml < "$2"
  printf '%s' "$3" | wrangler secret put APPSTORE_KEY_ID --config wrangler.toml
  printf '%s' "$4" | wrangler secret put APPSTORE_ISSUER_ID --config wrangler.toml
  echo "Done. Keep the .p8 file somewhere safe: Apple lets you download it only once. It must NOT go into the repo."
  exit 0
fi

if [ "$1" = "play" ]; then
  # The Android app's purchases: the JSON key of a Google Cloud service account that is invited in Play Console with access to
  # orders (the Worker verifies and ACKNOWLEDGES every purchase; without it Play refunds them after three days).
  [ -f "$2" ] || { echo "Usage: bash tools/paywall-setup.sh play /path/to/service-account-key.json"; exit 1; }
  python3 -c 'import json,sys; k=json.load(open(sys.argv[1])); assert k.get("client_email") and k.get("private_key"), "not a service account key"' "$2"
  wrangler secret put PLAY_SERVICE_ACCOUNT --config wrangler.toml < "$2"
  echo "Done. Delete the downloaded key file (or keep it offline): it must NOT go into the repo. Then deploy (npm run deploy)."
  exit 0
fi

if [ "$1" = "pack" ]; then
  # Turns the PACK bucket binding on once the bucket headliner-media exists (tools/media-pack/upload.sh creates it).
  wrangler r2 bucket list 2>/dev/null | grep -q "headliner-media" || { echo "The bucket headliner-media does not exist yet: run tools/media-pack/upload.sh first."; exit 1; }
  python3 - <<'PY'
import re
p = "wrangler.toml"
s = open(p).read()
s = s.replace('# [[r2_buckets]]\n# binding = "PACK"\n# bucket_name = "headliner-media"', '[[r2_buckets]]\nbinding = "PACK"\nbucket_name = "headliner-media"')
open(p, "w").write(s)
PY
  echo "wrangler.toml now binds the bucket. Commit that change, then deploy."
  exit 0
fi

if [ "$1" = "paddle" ]; then
  echo "Paste the notification destination's SECRET KEY from Paddle (Paddle > Events > Notifications, the destination's Edit destination), then Enter:"
  wrangler secret put PADDLE_WEBHOOK_SECRET --config wrangler.toml
  exit 0
fi

# 1. The database (its id goes into wrangler.toml, replacing the commented block).
if grep -q '^# \[\[d1_databases\]\]' wrangler.toml; then
  ID=$(wrangler d1 list --json 2>/dev/null | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{try{const r=JSON.parse(s).find(d=>d.name==="'$NAME'");if(r)console.log(r.uuid)}catch{}})')
  if [ -z "$ID" ]; then
    echo "Creating the database $NAME ..."
    ID=$(wrangler d1 create $NAME 2>&1 | grep -o 'database_id = "[^"]*"' | head -1 | cut -d'"' -f2)
  else
    echo "The database $NAME exists already ($ID)."
  fi
  [ -n "$ID" ] || { echo "Could not get the database id. Run: wrangler d1 create $NAME   and put its id in wrangler.toml"; exit 1; }
  python3 - "$ID" <<'PY'
import re, sys
p = "wrangler.toml"
s = open(p).read()
s = re.sub(r'# \[\[d1_databases\]\]\n# binding = "DB"\n# database_name = "headliner-db"\n# database_id = "[^"\n]*"\n# migrations_dir = "migrations"',
           '[[d1_databases]]\nbinding = "DB"\ndatabase_name = "headliner-db"\ndatabase_id = "%s"\nmigrations_dir = "migrations"' % sys.argv[1], s)
open(p, "w").write(s)
PY
  echo "wrangler.toml now has the database. Commit that change."
fi

# 2. The tables.
wrangler d1 migrations apply $NAME --remote --config wrangler.toml

# 3. Secrets (the values are never printed or saved in a file).
if secret_exists SESSION_SECRET; then echo "SESSION_SECRET is set."; else
  openssl rand -base64 48 | tr -d '\n' | wrangler secret put SESSION_SECRET --config wrangler.toml
fi
if secret_exists RESEND_API_KEY; then echo "RESEND_API_KEY is set."; else
  echo "Paste a Resend API key (it sends the sign-in emails from headliner@grooveline.org; a key limited to sending is enough), then Enter:"
  wrangler secret put RESEND_API_KEY --config wrangler.toml
fi
echo
echo "Done. Next: npm run deploy (the paywall stays OFF), then try it in your own browser: grooveline.org/headliner/api/preview?on=1"
