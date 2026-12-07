#!/usr/bin/env bash
set -euo pipefail

host="${1:-nixos-laptop}"
item_name="${host} backup"
remote_dir="backup/crypt"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
umask 077

case "$(bw status | jq -r .status)" in
  unauthenticated) BW_SESSION="$(bw login --raw)" ;;
  locked) BW_SESSION="$(bw unlock --raw)" ;;
  *) BW_SESSION="${BW_SESSION:-}" ;;
esac
export BW_SESSION
bw sync >/dev/null

field() {
  jq -r --arg n "$1" '.fields[] | select(.name == $n) | .value' <<<"$item"
}

if item="$(bw get item "$item_name" 2>/dev/null)"; then
  echo "Using the secrets in Bitwarden item \"$item_name\"."
  client_id="$(field client_id)"
  client_secret="$(field client_secret)"
  restic_password="$(field restic_password)"
  crypt_password="$(field crypt_password)"
  crypt_password2="$(field crypt_password2)"
else
  read -rp "Google OAuth client ID: " client_id
  read -rsp "Google OAuth client secret: " client_secret
  echo
  restic_password="$(bw generate -uln --length 48)"
  crypt_password="$(bw generate -uln --length 48)"
  crypt_password2="$(bw generate -uln --length 48)"
  bw get template item | jq \
    --arg name "$item_name" \
    --arg client_id "$client_id" \
    --arg client_secret "$client_secret" \
    --arg restic_password "$restic_password" \
    --arg crypt_password "$crypt_password" \
    --arg crypt_password2 "$crypt_password2" \
    --arg notes "restic repo: rclone:gdrive:backup/restic. rclone crypt: gdrive:${remote_dir} (filename_encryption=standard, directory_name_encryption=true)." \
    '.type = 2 | .name = $name | .notes = $notes | .login = null
     | .secureNote = {type: 0}
     | .fields = [
         {name: "client_id", value: $client_id, type: 0},
         {name: "client_secret", value: $client_secret, type: 1},
         {name: "restic_password", value: $restic_password, type: 1},
         {name: "crypt_password", value: $crypt_password, type: 1},
         {name: "crypt_password2", value: $crypt_password2, type: 1}
       ]' | bw encode | bw create item >/dev/null
  echo "Saved the secrets in Bitwarden item \"$item_name\"."
fi

conf="$work/rclone.conf"
echo "Sign in to Google in the browser window that opens."
rclone config create gdrive drive \
  client_id="$client_id" \
  client_secret="$client_secret" \
  scope=drive.file \
  --config "$conf" >/dev/null
rclone config create gcrypt crypt \
  remote="gdrive:${remote_dir}" \
  filename_encryption=standard \
  directory_name_encryption=true \
  password="$crypt_password" \
  password2="$crypt_password2" \
  --config "$conf" >/dev/null
rclone mkdir gcrypt: --config "$conf"
rclone lsd gdrive:backup --config "$conf"

printf '%s' "$restic_password" >"$work/restic-password"
stage=".backup-setup-$$"
rex -S "$host" cp -r "$work" ":$stage"
session="$(rex -S "$host" new "$stage" --keep-open -- bash -c "
  set -e
  sudo install -D -m 600 -o root -g root ~/$stage/rclone.conf /etc/rclone/rclone.conf
  sudo install -D -m 600 -o root -g root ~/$stage/restic-password /etc/restic/password
  rm -rf ~/$stage
")"
block="$(rex -S "$host" block list -s "$session" | awk 'NR == 2 { print $2 }')"
rc=0
rex -S "$host" wait "$block" || rc=$?
rex -S "$host" kill "$session" >/dev/null
[ "$rc" -eq 0 ] || { echo "Install on $host failed with status $rc." >&2; exit "$rc"; }
echo "Installed /etc/rclone/rclone.conf and /etc/restic/password on $host."
