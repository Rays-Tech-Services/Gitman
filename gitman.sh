#!/usr/bin/env bash
# gitman.sh — Git Management TUI
# Requires: git, whiptail, and optionally tea and/or gh

CONFIG_DIR="$HOME/.config/gitman"
CONFIG_FILE="$CONFIG_DIR/config"
SERVERS_FILE="$CONFIG_DIR/servers"
REPOS_FILE="$CONFIG_DIR/repos"

mkdir -p "$CONFIG_DIR"

# ─────────────────────────────────────────────
# COLORS / HELPERS
# ─────────────────────────────────────────────

TERM_HEIGHT=$(tput lines)
TERM_WIDTH=$(tput cols)
BOX_H=$((TERM_HEIGHT - 6))
BOX_W=$((TERM_WIDTH - 10))
[[ $BOX_W -gt 100 ]] && BOX_W=100
[[ $BOX_H -gt 30 ]]  && BOX_H=30

msg()      { whiptail --title "gitman" --msgbox "$1" 10 60 3>&1 1>&2 2>&3; }
confirm()  { whiptail --title "gitman" --yesno "$1" 10 60 3>&1 1>&2 2>&3; }
input()    { whiptail --title "gitman" --inputbox "$1" 10 60 "$2" 3>&1 1>&2 2>&3; }
password() { whiptail --title "gitman" --passwordbox "$1" 10 60 3>&1 1>&2 2>&3; }

load_config() {
  [[ -f "$CONFIG_FILE" ]] && source "$CONFIG_FILE"
}

save_config() {
  cat > "$CONFIG_FILE" <<EOF
CLI_TOOL="${CLI_TOOL}"
DEFAULT_USER="${DEFAULT_USER}"
DEFAULT_EMAIL="${DEFAULT_EMAIL}"
EOF
}

# ─────────────────────────────────────────────
# SETUP WIZARD
# ─────────────────────────────────────────────

wizard() {
  whiptail --title "gitman — Setup Wizard" --msgbox \
    "Welcome to gitman!\n\nThis wizard will get you set up in about 30 seconds." \
    12 60

  # Name + email
  DEFAULT_USER=$(input "Your git display name:" "$(git config --global user.name 2>/dev/null)")
  [[ -z "$DEFAULT_USER" ]] && { msg "Name can't be empty."; wizard; return; }

  DEFAULT_EMAIL=$(input "Your git email:" "$(git config --global user.email 2>/dev/null)")
  [[ -z "$DEFAULT_EMAIL" ]] && { msg "Email can't be empty."; wizard; return; }

  git config --global user.name  "$DEFAULT_USER"
  git config --global user.email "$DEFAULT_EMAIL"

  # CLI tool
  TOOLS=()
  command -v tea &>/dev/null && TOOLS+=("tea" "Gitea CLI (tea)" ON)
  command -v gh  &>/dev/null && TOOLS+=("gh"  "GitHub CLI (gh)"  OFF)
  TOOLS+=("none" "Just plain git" OFF)

  if [[ ${#TOOLS[@]} -eq 0 ]]; then
    CLI_TOOL="none"
  else
    CLI_TOOL=$(whiptail --title "gitman" --radiolist \
      "Which CLI tool do you want to use for repo/PR management?" \
      15 60 5 "${TOOLS[@]}" 3>&1 1>&2 2>&3)
    [[ -z "$CLI_TOOL" ]] && CLI_TOOL="none"
  fi

  save_config
  setup_servers
  msg "All set! gitman is ready to go."
}

# ─────────────────────────────────────────────
# SERVER MANAGEMENT
# ─────────────────────────────────────────────

setup_servers() {
  whiptail --title "gitman — Servers" --msgbox \
    "Now let's add your git servers.\nYou can add more later from the main menu." \
    10 60

  add_server
}

add_server() {
  local name url user
  name=$(input "Server nickname (e.g. rts, github):")
  [[ -z "$name" ]] && return

  url=$(input "Server base URL (e.g. https://git.raystechservices.com):")
  [[ -z "$url" ]] && return

  user=$(input "Your username on this server:")
  [[ -z "$user" ]] && return

  echo "${name}|${url}|${user}" >> "$SERVERS_FILE"
  msg "Server '${name}' saved."
}

list_servers() {
  [[ ! -f "$SERVERS_FILE" ]] && { msg "No servers configured yet."; return; }
  local entries=()
  while IFS='|' read -r name url user; do
    entries+=("$name" "$url ($user)")
  done < "$SERVERS_FILE"

  whiptail --title "gitman — Servers" --menu "Your servers:" \
    $BOX_H $BOX_W 10 "${entries[@]}" 3>&1 1>&2 2>&3
}

delete_server() {
  [[ ! -f "$SERVERS_FILE" ]] && { msg "No servers configured."; return; }
  local entries=()
  while IFS='|' read -r name url user; do
    entries+=("$name" "$url ($user)")
  done < "$SERVERS_FILE"

  local choice
  choice=$(whiptail --title "gitman — Delete Server" --menu \
    "Select server to remove:" $BOX_H $BOX_W 10 "${entries[@]}" 3>&1 1>&2 2>&3)
  [[ -z "$choice" ]] && return

  confirm "Delete server '$choice'?" && \
    sed -i "/^${choice}|/d" "$SERVERS_FILE" && \
    msg "Server '$choice' removed."
}

servers_menu() {
  while true; do
    local choice
    choice=$(whiptail --title "gitman — Server Management" --menu "Servers:" \
      $BOX_H $BOX_W 10 \
      "1" "Add a server" \
      "2" "List servers" \
      "3" "Delete a server" \
      "4" "Back" \
      3>&1 1>&2 2>&3)
    case "$choice" in
      1) add_server ;;
      2) list_servers ;;
      3) delete_server ;;
      *) return ;;
    esac
  done
}

# ─────────────────────────────────────────────
# REPO HELPERS
# ─────────────────────────────────────────────

get_server_url() {
  local name="$1"
  grep "^${name}|" "$SERVERS_FILE" 2>/dev/null | cut -d'|' -f2
}

get_server_user() {
  local name="$1"
  grep "^${name}|" "$SERVERS_FILE" 2>/dev/null | cut -d'|' -f3
}

pick_server() {
  [[ ! -f "$SERVERS_FILE" ]] && { msg "No servers configured. Add one first."; return 1; }
  local entries=()
  while IFS='|' read -r name url user; do
    entries+=("$name" "$url")
  done < "$SERVERS_FILE"
  whiptail --title "gitman" --menu "$1" $BOX_H $BOX_W 10 "${entries[@]}" 3>&1 1>&2 2>&3
}

pick_multi_server() {
  [[ ! -f "$SERVERS_FILE" ]] && { msg "No servers configured."; return 1; }
  local entries=()
  while IFS='|' read -r name url user; do
    entries+=("$name" "$url" OFF)
  done < "$SERVERS_FILE"
  whiptail --title "gitman" --checklist "$1" $BOX_H $BOX_W 10 "${entries[@]}" 3>&1 1>&2 2>&3
}

# ─────────────────────────────────────────────
# INIT / NEW REPO
# ─────────────────────────────────────────────

init_repo() {
  local cwd
  cwd=$(pwd)

  if [[ -d ".git" ]]; then
    msg "This folder is already a git repo."
    return
  fi

  confirm "Initialize a new git repo in:\n$cwd?" || return

  local branch
  branch=$(input "Default branch name:" "main")
  [[ -z "$branch" ]] && branch="main"

  git init -b "$branch"

  # Pick server(s) to push to
  local servers
  servers=$(pick_multi_server "Which servers should this repo live on?")
  [[ -z "$servers" ]] && { msg "No servers selected. Repo initialized locally only."; return; }

  local repo_name
  repo_name=$(input "Repository name:" "$(basename "$cwd")")
  [[ -z "$repo_name" ]] && return

  local private_flag=""
  confirm "Make this repo private?" && private_flag="--private"

  # Create repo on each selected server
  for srv in $servers; do
    srv="${srv//\"/}"
    local url user remote_url
    url=$(get_server_url "$srv")
    user=$(get_server_user "$srv")
    remote_url="${url}/${user}/${repo_name}.git"

    case "$CLI_TOOL" in
      tea)
        tea repos create --name "$repo_name" $private_flag --login "$srv" 2>/dev/null && \
          msg "Repo created on $srv via tea." || msg "Couldn't create on $srv — create it manually on the web UI."
        ;;
      gh)
        gh repo create "$repo_name" $private_flag 2>/dev/null && \
          msg "Repo created on GitHub via gh." || msg "Couldn't create via gh."
        ;;
      *)
        msg "Create the repo manually on $url, then continue."
        ;;
    esac

    # Add remotes — first server is 'origin', rest get the server name
    if ! git remote get-url origin &>/dev/null; then
      git remote add origin "$remote_url"
    else
      git remote set-url --add origin "$remote_url"
    fi
  done

  # Initial commit
  if confirm "Create an initial commit?"; then
    local commit_msg
    commit_msg=$(input "Commit message:" "Initial commit")
    git add -A
    git commit -m "$commit_msg"
    git push -u origin "$branch" && msg "Pushed to remote(s)!" || msg "Push failed — check your credentials/token."
  fi
}

link_existing_repo() {
  local cwd
  cwd=$(pwd)

  if [[ -d ".git" ]]; then
    msg "This folder already has a .git directory."
    return
  fi

  confirm "Link '$cwd' to an existing remote repo?" || return

  local servers
  servers=$(pick_multi_server "Which server(s) is the repo on?")
  [[ -z "$servers" ]] && return

  local repo_name
  repo_name=$(input "Repository name on the server:" "$(basename "$cwd")")
  [[ -z "$repo_name" ]] && return

  git init

  local branch
  branch=$(input "Branch to track:" "main")

  for srv in $servers; do
    srv="${srv//\"/}"
    local url user remote_url
    url=$(get_server_url "$srv")
    user=$(get_server_user "$srv")
    remote_url="${url}/${user}/${repo_name}.git"

    if ! git remote get-url origin &>/dev/null; then
      git remote add origin "$remote_url"
    else
      git remote set-url --add origin "$remote_url"
    fi
  done

  git fetch origin
  git checkout -b "$branch" --track "origin/$branch" 2>/dev/null || \
    git checkout "$branch" 2>/dev/null || \
    msg "Couldn't checkout '$branch' — you may need to pull manually."

  msg "Linked! Remotes configured."
}

# ─────────────────────────────────────────────
# PUSH
# ─────────────────────────────────────────────

quick_push() {
  if [[ ! -d ".git" ]]; then
    msg "Not a git repo. cd into one first."
    return
  fi

  local changed
  changed=$(git status --porcelain)
  if [[ -z "$changed" ]]; then
    msg "Nothing to commit — working tree is clean."
    return
  fi

  local commit_msg
  commit_msg=$(input "Commit message:" "")
  [[ -z "$commit_msg" ]] && return

  local branch
  branch=$(git branch --show-current)

  git add -A
  git commit -m "$commit_msg"
  git push origin "$branch" && msg "Pushed to all remotes!" || msg "Push failed — check output above."
}

selective_push() {
  if [[ ! -d ".git" ]]; then
    msg "Not a git repo."
    return
  fi

  # Build checklist of changed files
  local files=()
  while IFS= read -r line; do
    local status="${line:0:2}"
    local file="${line:3}"
    files+=("$file" "$status" OFF)
  done < <(git status --porcelain)

  if [[ ${#files[@]} -eq 0 ]]; then
    msg "No changed files."
    return
  fi

  local selected
  selected=$(whiptail --title "gitman — Select Files" --checklist \
    "Select files to include:" $BOX_H $BOX_W 15 "${files[@]}" 3>&1 1>&2 2>&3)
  [[ -z "$selected" ]] && return

  local commit_msg
  commit_msg=$(input "Commit message:" "")
  [[ -z "$commit_msg" ]] && return

  local branch
  branch=$(git branch --show-current)

  # Stage only selected files
  for f in $selected; do
    f="${f//\"/}"
    git add "$f"
  done

  git commit -m "$commit_msg"
  git push origin "$branch" && msg "Pushed selected files!" || msg "Push failed."
}

# ─────────────────────────────────────────────
# PULL REQUEST
# ─────────────────────────────────────────────

create_pr() {
  if [[ ! -d ".git" ]]; then
    msg "Not a git repo."
    return
  fi

  local branch
  branch=$(git branch --show-current)

  local title
  title=$(input "PR title:" "")
  [[ -z "$title" ]] && return

  local body
  body=$(input "PR description (optional):" "")

  local base
  base=$(input "Base branch to merge into:" "main")

  # Optional: selective file staging for the PR branch
  local changed
  changed=$(git status --porcelain)
  if [[ -n "$changed" ]]; then
    if confirm "You have uncommitted changes. Stage and commit them for this PR?"; then
      selective_push
    fi
  fi

  case "$CLI_TOOL" in
    tea)
      local pr_out
      pr_out=$(tea pulls create \
        --title "$title" \
        --description "$body" \
        --base "$base" \
        --head "$branch" 2>&1)
      msg "tea output:\n$pr_out"
      ;;
    gh)
      local pr_out
      pr_out=$(gh pr create \
        --title "$title" \
        --body "$body" \
        --base "$base" \
        --head "$branch" 2>&1)
      msg "gh output:\n$pr_out"
      ;;
    *)
      msg "No CLI tool configured for PR creation.\nCreate it manually on the web UI."
      ;;
  esac
}

# ─────────────────────────────────────────────
# STATUS
# ─────────────────────────────────────────────

show_status() {
  if [[ ! -d ".git" ]]; then
    msg "Not a git repo."
    return
  fi

  local branch remotes status_out log_out
  branch=$(git branch --show-current)
  remotes=$(git remote -v | head -10)
  status_out=$(git status --short)
  log_out=$(git log --oneline -5 2>/dev/null)

  whiptail --title "gitman — Status: $branch" --msgbox \
"Branch: $branch

── Remotes ──────────────────────
$remotes

── Changed Files ─────────────────
${status_out:-nothing changed}

── Last 5 Commits ────────────────
$log_out" \
    $BOX_H $BOX_W
}

# ─────────────────────────────────────────────
# MULTI-REMOTE SYNC
# ─────────────────────────────────────────────

manage_remotes() {
  if [[ ! -d ".git" ]]; then
    msg "Not a git repo."
    return
  fi

  while true; do
    local choice
    choice=$(whiptail --title "gitman — Remotes" --menu \
      "Current remotes:\n$(git remote -v | head -10)" \
      $BOX_H $BOX_W 10 \
      "1" "Add server as push remote" \
      "2" "Remove a remote" \
      "3" "Show all remotes" \
      "4" "Back" \
      3>&1 1>&2 2>&3)

    case "$choice" in
      1)
        local srv
        srv=$(pick_server "Pick server to add as remote:")
        [[ -z "$srv" ]] && continue
        local url user repo_name
        url=$(get_server_url "$srv")
        user=$(get_server_user "$srv")
        repo_name=$(input "Repo name on $srv:" "$(basename "$(pwd)")")
        [[ -z "$repo_name" ]] && continue
        git remote set-url --add origin "${url}/${user}/${repo_name}.git"
        msg "Added $srv to origin push URLs."
        ;;
      2)
        local remotes=()
        while read -r r; do remotes+=("$r" "$r"); done < <(git remote)
        local to_remove
        to_remove=$(whiptail --title "gitman" --menu "Remove remote:" \
          $BOX_H $BOX_W 10 "${remotes[@]}" 3>&1 1>&2 2>&3)
        [[ -n "$to_remove" ]] && git remote remove "$to_remove" && msg "Removed '$to_remove'."
        ;;
      3)
        msg "$(git remote -v)"
        ;;
      *) return ;;
    esac
  done
}

# ─────────────────────────────────────────────
# MAIN MENU
# ─────────────────────────────────────────────

main_menu() {
  load_config

  # First run wizard
  if [[ ! -f "$CONFIG_FILE" ]]; then
    wizard
    load_config
  fi

  local cwd_label
  cwd_label=$(pwd)
  [[ -d ".git" ]] && cwd_label="$cwd_label  [git: $(git branch --show-current 2>/dev/null)]"

  while true; do
    local choice
    choice=$(whiptail --title "gitman  —  $cwd_label" \
      --menu "What do you want to do?" \
      $BOX_H $BOX_W 15 \
      "1"  "⚡ Quick push (stage all + commit + push)" \
      "2"  "📂 Selective push (pick files)" \
      "3"  "📋 Status & recent commits" \
      "4"  "🔀 Create a pull request" \
      "5"  "🆕 Init new repo here" \
      "6"  "🔗 Link folder to existing remote repo" \
      "7"  "🌐 Manage remotes (multi-server push)" \
      "8"  "🖥  Server management" \
      "9"  "⚙️  Re-run setup wizard" \
      "0"  "Exit" \
      3>&1 1>&2 2>&3)

    case "$choice" in
      1) quick_push ;;
      2) selective_push ;;
      3) show_status ;;
      4) create_pr ;;
      5) init_repo ;;
      6) link_existing_repo ;;
      7) manage_remotes ;;
      8) servers_menu ;;
      9) wizard; load_config ;;
      0|"") exit 0 ;;
    esac

    # Refresh label after actions
    cwd_label=$(pwd)
    [[ -d ".git" ]] && cwd_label="$cwd_label  [git: $(git branch --show-current 2>/dev/null)]"
  done
}

main_menu
