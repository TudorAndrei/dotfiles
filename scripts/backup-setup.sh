#!/usr/bin/env bash
set -euo pipefail

host="${1:-nixos-laptop}"
client_from="${CLIENT_FROM:-}"
client_remote="${CLIENT_REMOTE:-gdrive}"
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

remote_cp() {
  local target="$1" hold rc=0
  shift
  hold="$(rex -S "$target" new ".backup-setup-cp-$$" -- sleep 600)"
  rex -S "$target" cp "$@" || rc=$?
  rex -S "$target" kill "$hold" >/dev/null
  return "$rc"
}

remote_run() {
  local target="$1" label="$2" script="$3" session block rc=0
  session="$(rex -S "$target" new "$label" --keep-open -- bash -c "$script")"
  block="$(rex -S "$target" block list -s "$session" | awk 'NR == 2 { print $2 }')"
  rex -S "$target" wait "$block" || rc=$?
  rex -S "$target" kill "$session" >/dev/null
  if [ "$rc" -ne 0 ]; then
    echo "The command on $target failed with status $rc." >&2
    exit "$rc"
  fi
}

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
  if [ -n "$client_from" ]; then
    export_file=".rclone-client-$$.json"
    remote_run "$client_from" ".rclone-client-$$" \
      "umask 077; rclone config dump | jq '.\"$client_remote\" | {client_id, client_secret}' > ~/$export_file"
    remote_cp "$client_from" ":$export_file" "$work/client.json"
    remote_run "$client_from" ".rclone-client-$$" "rm -f ~/$export_file"
    client_id="$(jq -r .client_id "$work/client.json")"
    client_secret="$(jq -r .client_secret "$work/client.json")"
    echo "Using the OAuth client from $client_from ($client_remote)."
  else
    read -rp "Google OAuth client ID: " client_id
    read -rsp "Google OAuth client secret: " client_secret
    echo
  fi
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
remote_cp "$host" -r "$work" ":$stage"
remote_run "$host" "$stage" "
  set -e
  sudo install -D -m 600 -o root -g root ~/$stage/rclone.conf /etc/rclone/rclone.conf
  sudo install -D -m 600 -o root -g root ~/$stage/restic-password /etc/restic/password
  rm -rf ~/$stage
"
echo "Installed /etc/rclone/rclone.conf and /etc/restic/password on $host."
