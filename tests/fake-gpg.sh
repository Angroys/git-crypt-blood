#!/bin/sh
# Stand-in for gpg in the tests. It does no encryption: it only records the
# recipient, and "decrypts" if FAKE_GPG_SECRET names that recipient.
alice=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
bob=BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB

list_key() {
    echo "pub:u:255:22:0000000000000000:1:::u:::scESC::::::23::0:"
    echo "fpr:::::::::$1:"
    echo "uid:u::::1::0000::$2 <$2@example.com>::::::::::0:"
    echo "sub:u:255:18:1111111111111111:1::::::e::::::23:"
    echo "fpr:::::::::1111111111111111111111111111111111111111:"
}

action=
while [ $# -gt 0 ]; do
    case $1 in
        --list-keys) action=list ;;
        --list-secret-keys) action=secret ;;
        -e) action=encrypt ;;
        -d) action=decrypt ;;
        -o) output=$2; shift ;;
        -r) recipient=${2#0x}; shift ;;
        --trust-model) shift ;;
        -*) ;;
        *) operand=$1 ;;
    esac
    shift
done

case $action in
    list)
        case $operand in
            alice*|0x$alice) list_key $alice alice ;;
            bob*|0x$bob) list_key $bob bob ;;
            example.com) list_key $alice alice; list_key $bob bob ;;
            *) exit 2 ;;
        esac ;;
    secret) [ -z "$FAKE_GPG_SECRET" ] || list_key "$FAKE_GPG_SECRET" someone ;;
    encrypt) { echo "$recipient"; cat; } > "$output" ;;
    decrypt)
        [ "$(head -n 1 "$operand")" = "$FAKE_GPG_SECRET" ] || exit 2
        tail -n +2 "$operand" ;;
    *) exit 2 ;;
esac
