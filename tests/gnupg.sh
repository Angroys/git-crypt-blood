#!/bin/zsh
# SPDX-License-Identifier: GPL-3.0-or-later
# Key sharing with the real GnuPG and the original git-crypt, in both directions.
#   GIT_CRYPT_BLOOD=/path/to/git-crypt-blood tests/gnupg.sh
# Makes throwaway keys in a new folder under /tmp and removes it again. Never uses ~/.gnupg.
set -u
OURS=${GIT_CRYPT_BLOOD:?set it to the built program}
ORIG=${GIT_CRYPT_ORIGINAL:-$(command -v git-crypt)} || { echo "git-crypt not found"; exit 1; }
command -v gpg >/dev/null || { echo "gpg not found"; exit 1; }
# Short, because gpg-agent's socket path may not be longer than 104 bytes.
G=$(mktemp -d /tmp/gcb.XXXXXX) || exit 1
T=$G/work; mkdir $T
export HOME=$T GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com
cleanup() { for h in $G/a $G/b $G/n; do GNUPGHOME=$h gpgconf --kill all; done; rm -rf $G; }
trap cleanup EXIT
P=0; F=0
ok() { if eval "$2"; then P=$((P+1)); else F=$((F+1)); echo "FAIL: $1"; fi }
mkdir -m 700 $G/a $G/b $G/n
for who in a:alice b:bob n:nobody; do
  GNUPGHOME=$G/${who%%:*} gpg --batch --quiet --passphrase '' --quick-generate-key "${who##*:} <${who##*:}@example.com>" ed25519/cert,sign+cv25519/encr never 2>/dev/null ||
  GNUPGHOME=$G/${who%%:*} gpg --batch --quiet --passphrase '' --quick-generate-key "${who##*:} <${who##*:}@example.com>" default default never
done
# Alice knows Bob's public key but has not certified it.
GNUPGHOME=$G/b gpg --armor --export bob@example.com | GNUPGHOME=$G/a gpg --batch --quiet --import
fpr() { GNUPGHOME=$G/$1 gpg --batch --with-colons --list-keys $2 | awk -F: '/^fpr/{print $10; exit}' }
FA=$(fpr a alice); FB=$(fpr b bob)
enc() { [ "$(head -c 10 $1 | xxd -p)" = 00474954435259505400 ] }
for pair in "$OURS $ORIG" "$ORIG $OURS"; do
  X=${pair% *}; Y=${pair#* }
  R=$T/r; cd $T; rm -rf $R; git init -q $R; cd $R
  export GNUPGHOME=$G/a
  $X init 2>/dev/null; $X init -k team 2>/dev/null
  printf 'secret* filter=git-crypt diff=git-crypt\n*.team filter=git-crypt-team diff=git-crypt-team\n' > .gitattributes
  echo dawn > secret.txt; echo plan > p.team; head -c 300000 /dev/urandom > secret.bin; cp secret.bin $T/bin
  git add -A; git commit -qm x
  $X add-gpg-user alice@example.com >/dev/null 2>&1; ok "add own key" "[ $? = 0 ]"
  $X add-gpg-user -k team 0x$FA >/dev/null 2>&1; ok "add to named key" "[ $? = 0 ]"
  $X add-gpg-user bob@example.com >/dev/null 2>&1; ok "uncertified key refused" "[ $? = 1 ]"
  ok "no file left" "[ ! -s .git-crypt/keys/default/0/$FB.gpg ]"; rm -f .git-crypt/keys/default/0/$FB.gpg
  $X add-gpg-user --trusted bob@example.com >/dev/null 2>&1; ok "trusted adds it" "[ $? = 0 ]"
  ok "bob's file is committed" "git cat-file -e HEAD:.git-crypt/keys/default/0/$FB.gpg"
  ok "log names bob" "git log -1 --format=%B | grep -q 'bob <bob@example.com>'"
  $X export-key $T/k1; ok "file decrypts to exported key" "gpg -q -d .git-crypt/keys/default/0/$FA.gpg 2>/dev/null | cmp -s - $T/k1"
  for who in a b; do for tool in $X $Y; do
    export GNUPGHOME=$G/$who
    C=$T/c; cd $T; rm -rf $C; git clone -q $R $C; cd $C
    ok "clone is locked" "enc secret.txt && enc p.team"
    $tool unlock >/dev/null 2>&1; ok "unlock $who" "[ $? = 0 ]"
    ok "contents" "[ \"\$(cat secret.txt)\" = dawn ] && cmp -s secret.bin $T/bin"
    if [ $who = a ]; then ok "team readable" "[ \"\$(cat p.team)\" = plan ]"; else ok "team still locked" "enc p.team"; fi
    ok "clean" "[ -z \"\$(git status --porcelain)\" ]"
    $tool lock --all; ok "locks again" "[ $? = 0 ] && enc secret.txt"
  done; done
  for tool in $X $Y; do
    export GNUPGHOME=$G/n; $tool unlock >$T/o 2>&1; ok "stranger refused" "[ $? = 1 ] && grep -q 'no GPG secret key' $T/o && enc secret.txt"
  done
  # A damaged key file must not unlock.
  export GNUPGHOME=$G/b; f=.git-crypt/keys/default/0/$FB.gpg; head -c 60 $f > $T/x; cat $T/x > $f; git commit -qam bad
  for tool in $X $Y; do $tool unlock >/dev/null 2>&1; ok "damaged file refused" "[ $? = 1 ] && enc secret.txt"; done
done
echo "passed $P failed $F"
[ $F = 0 ]
