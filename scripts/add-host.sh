#!/usr/bin/env bash
# Create or update a Zabbix host with an agent interface, host group, and template.
# Uses the Zabbix 7.x/8.x JSON-RPC API (username login, Bearer authorization).
set -euo pipefail

ZBX_URL="${ZBX_URL:-http://localhost:${WEB_PORT:-8180}/api_jsonrpc.php}"
ZBX_USER="${ZBX_USER:-Admin}"
ZBX_PASS="${ZBX_PASS:-}"
ZBX_API_TOKEN="${ZBX_API_TOKEN:-}"
ZBX_GROUP="Linux servers"
ZBX_TEMPLATE="Linux by Zabbix agent"
AGENT_PORT="10050"

usage() {
  cat <<EOF
Usage: $(basename "$0") <hostname> [ip] [--group "<group name>"] [--template "<template name>"]

Authentication (first match wins):
  ZBX_API_TOKEN   Zabbix API token (recommended)
  ZBX_USER/ZBX_PASS   Username and password; you are prompted for the password if ZBX_PASS is unset

Env overrides:
  ZBX_URL    (default: $ZBX_URL)
  ZBX_USER   (default: $ZBX_USER)

Examples:
  $(basename "$0") ubuntu-workstation 192.168.1.30
  ZBX_API_TOKEN=... $(basename "$0") myhost 10.0.0.5 --group "Linux servers"
EOF
}

HOSTNAME_ARG=""
HOSTIP=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help)  usage; exit 0 ;;
    --group)    [[ $# -ge 2 ]] || { echo "Error: --group needs a value"; exit 1; }; ZBX_GROUP="$2"; shift 2 ;;
    --template) [[ $# -ge 2 ]] || { echo "Error: --template needs a value"; exit 1; }; ZBX_TEMPLATE="$2"; shift 2 ;;
    -*)         echo "Unknown option: $1"; usage; exit 1 ;;
    *)
      if [[ -z "$HOSTNAME_ARG" ]]; then HOSTNAME_ARG="$1"
      elif [[ -z "$HOSTIP" ]]; then HOSTIP="$1"
      else echo "Unexpected argument: $1"; usage; exit 1
      fi
      shift ;;
  esac
done

if [[ -z "$HOSTNAME_ARG" ]]; then
  echo "Error: hostname is required."; usage; exit 1
fi

for bin in curl jq; do
  command -v "$bin" >/dev/null 2>&1 || { echo "Missing dependency: $bin (try: sudo apt install -y $bin)"; exit 1; }
done

if [[ -z "$HOSTIP" ]]; then
  HOSTIP="$(hostname -I 2>/dev/null | awk '{print $1}')"
  [[ -n "$HOSTIP" ]] || { echo "Error: Unable to auto-detect IP. Pass it explicitly."; exit 1; }
fi

echo "==> Zabbix URL: $ZBX_URL"
echo "==> Hostname  : $HOSTNAME_ARG"
echo "==> IP        : $HOSTIP"
echo "==> Group     : $ZBX_GROUP"
echo "==> Template  : $ZBX_TEMPLATE"

AUTH_TOKEN="$ZBX_API_TOKEN"

# rpc <method> <params-json>: prints .result, or exits with the API error.
rpc() {
  local method="$1" params="$2" body resp
  body="$(jq -cn --arg m "$method" --argjson p "$params" '{jsonrpc:"2.0",method:$m,params:$p,id:1}')"
  local -a headers=(-H "Content-Type: application/json-rpc")
  [[ -n "$AUTH_TOKEN" ]] && headers+=(-H "Authorization: Bearer ${AUTH_TOKEN}")
  resp="$(curl -sS --fail-with-body "${headers[@]}" -X POST -d "$body" "$ZBX_URL")" || {
    echo "Error: HTTP request to $ZBX_URL failed." >&2; echo "$resp" >&2; exit 1; }
  if jq -e '.error' <<<"$resp" >/dev/null; then
    echo "API error from $method:" >&2
    jq '.error' <<<"$resp" >&2
    exit 1
  fi
  jq -c '.result' <<<"$resp"
}

if [[ -z "$AUTH_TOKEN" ]]; then
  if [[ -z "$ZBX_PASS" ]]; then
    read -r -s -p "Zabbix password for ${ZBX_USER}: " ZBX_PASS; echo
  fi
  AUTH_TOKEN="$(rpc user.login "$(jq -cn --arg u "$ZBX_USER" --arg p "$ZBX_PASS" '{username:$u,password:$p}')" | jq -r '.')"
  [[ -n "$AUTH_TOKEN" && "$AUTH_TOKEN" != "null" ]] || { echo "Error: Failed to authenticate." >&2; exit 1; }
  trap 'rpc user.logout "[]" >/dev/null 2>&1 || true' EXIT
fi
unset ZBX_PASS

# Host group
GROUPID="$(rpc hostgroup.get "$(jq -cn --arg g "$ZBX_GROUP" '{filter:{name:[$g]}}')" | jq -r '.[0].groupid // empty')"
if [[ -z "$GROUPID" ]]; then
  echo "==> Host group not found, creating: $ZBX_GROUP"
  GROUPID="$(rpc hostgroup.create "$(jq -cn --arg g "$ZBX_GROUP" '{name:$g}')" | jq -r '.groupids[0] // empty')"
fi
[[ -n "$GROUPID" ]] || { echo "Error: Could not obtain groupid."; exit 1; }

# Template: exact technical name, then exact visible name
TEMPLATEID="$(rpc template.get "$(jq -cn --arg t "$ZBX_TEMPLATE" '{filter:{host:[$t]}}')" | jq -r '.[0].templateid // empty')"
if [[ -z "$TEMPLATEID" ]]; then
  TEMPLATEID="$(rpc template.get "$(jq -cn --arg t "$ZBX_TEMPLATE" '{filter:{name:[$t]}}')" | jq -r '.[0].templateid // empty')"
fi
[[ -n "$TEMPLATEID" ]] || { echo "Error: Could not find template \"$ZBX_TEMPLATE\"."; exit 1; }

EXISTING_ID="$(rpc host.get "$(jq -cn --arg h "$HOSTNAME_ARG" '{filter:{host:[$h]}}')" | jq -r '.[0].hostid // empty')"
if [[ -n "$EXISTING_ID" ]]; then
  echo "==> Host \"$HOSTNAME_ARG\" already exists (id: $EXISTING_ID). Updating interface and templates..."
  # Zabbix 8.0 has no hostinterface.* methods, and host.update replaces the whole
  # interface list, so send every existing interface back with only the main agent
  # interface changed (or a new one appended).
  CURRENT="$(rpc host.get "$(jq -cn --arg id "$EXISTING_ID" '{hostids:[$id],output:["hostid"],selectInterfaces:"extend"}')" | jq -c '.[0].interfaces')"
  INTERFACES="$(jq -c --arg ip "$HOSTIP" --arg port "$AGENT_PORT" '
    map({interfaceid,type,main,useip,ip,dns,port} + (if .type == "2" then {details} else {} end))
    | if any(.type == "1" and .main == "1")
      then map(if .type == "1" and .main == "1" then .ip = $ip | .dns = "" | .port = $port | .useip = "1" else . end)
      else . + [{type:"1",main:"1",useip:"1",ip:$ip,dns:"",port:$port}]
      end' <<<"$CURRENT")"
  rpc host.update "$(jq -cn --arg id "$EXISTING_ID" --argjson i "$INTERFACES" '{hostid:$id,interfaces:$i}')" >/dev/null
  rpc host.massadd "$(jq -cn --arg h "$EXISTING_ID" --arg t "$TEMPLATEID" --arg g "$GROUPID" \
    '{hosts:[{hostid:$h}],templates:[{templateid:$t}],groups:[{groupid:$g}]}')" >/dev/null
  echo "==> Updated host \"$HOSTNAME_ARG\" (id: $EXISTING_ID)."
  exit 0
fi

NEW_ID="$(rpc host.create "$(jq -cn --arg h "$HOSTNAME_ARG" --arg ip "$HOSTIP" --arg port "$AGENT_PORT" \
  --arg g "$GROUPID" --arg t "$TEMPLATEID" \
  '{host:$h,interfaces:[{type:1,main:1,useip:1,ip:$ip,dns:"",port:$port}],groups:[{groupid:$g}],templates:[{templateid:$t}]}')" \
  | jq -r '.hostids[0] // empty')"
[[ -n "$NEW_ID" ]] || { echo "Error: host.create returned no host id."; exit 1; }
echo "==> Host created: \"$HOSTNAME_ARG\" (id: $NEW_ID)"
