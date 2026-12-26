# git-crypt-blood: a git-crypt alternative in Blood for transparent Git file encryption

git-crypt-blood is a macOS port of [git-crypt](https://github.com/AGWA/git-crypt) 0.8.0 written in [Blood](https://github.com/anomalyco/blood), part of the Mac on Blood project, that transparently encrypts chosen Git files when committed and decrypts them when checked out. It uses the same keys, encrypted files, `.git-crypt` directory and git attributes as git-crypt 0.8.0, so a repository made with either tool opens with the other. **This program has had no security audit.** Blood is pre-alpha and its cryptography library is young, so use the original git-crypt for real secrets and keep a backup of your keys.

**This program has had no security audit.** Blood is pre-alpha and its cryptography library is young. For real secrets use the original. Keep a backup of your keys.

Part of [Mac on Blood](https://github.com/Angroys/mac-on-blood), a collection of open source tools and Python libraries rebuilt in Blood.

## Usage

```sh
blood build --release -o git-crypt-blood   # Blood 0.0.23, in this folder; then put it on your PATH

cd my-repo
git-crypt-blood init
echo 'secrets/** filter=git-crypt diff=git-crypt' >> .gitattributes
git-crypt-blood status                     # check before you commit
git-crypt-blood export-key ../my-repo.key  # back this up, never commit it
git-crypt-blood lock
git-crypt-blood unlock ../my-repo.key
```

Set up `.gitattributes` before adding the secret files. `add-gpg-user USER_ID` shares the key through GnuPG, after which that person runs `unlock` with no arguments. `git-crypt-blood help` lists the rest.

## Cryptography

AES-256-CTR comes from CommonCrypto, which is part of macOS, because Blood's standard library has no public counter mode. SHA-1, random numbers and constant-time comparison come from Blood's standard library. HMAC is a few lines on top of its SHA-1, so that it can work in pieces.

## Differences from git-crypt

- A file that fails its integrity check produces an error and no output. git-crypt writes the bad data first and then fails.
- Large files need a temporary file in `TMPDIR`: from 512 KiB when decrypting, and from 8 MiB when encrypting. It is encrypted with a random key that is only kept in memory, readable by its owner only, and deleted as soon as it is opened. git-crypt uses one only when encrypting, and leaves its contents unencrypted.
- Files of 4 GiB or more are refused before anything is written.
- Key files are set to mode 0600 even when overwriting an existing file.
- File names that contain glob characters are handled literally, and `lock --all` skips files that are not valid key names.
- It runs on macOS only.

As in git-crypt, file names, sizes and commit messages are not encrypted, access cannot be revoked for past versions, and `rm-gpg-user`, `ls-gpg-users`, `refresh` and `status -z` are not implemented.

## Tests

```sh
GIT_CRYPT_BLOOD=$PWD/git-crypt-blood GIT_CRYPT_PEERS=/path/to/git-crypt blood test
GIT_CRYPT_BLOOD=$PWD/git-crypt-blood tests/gnupg.sh
```

The first runs published AES and HMAC vectors and compares whole repositories with the original in both directions, using a stub for GPG. `SKIP_INTEROP=1` leaves the comparisons out. The second shares keys through real GnuPG with throwaway keys.

Not tested: Intel Macs, file names that are not UTF-8, and GPG keys with a passphrase or on a smartcard.

## Speed and memory

Random data on an Apple M4, output to `/dev/null`, median time of seven runs (300 for 10 KB) and highest peak memory. The machine was also doing other work.

| | git-crypt 0.8.0 | | git-crypt-blood | |
|---|---|---|---|---|
| encrypt 10 KB | 6.4 ms | 4.1 MB | 3.3 ms | 2.7 MB |
| encrypt 1 MB | 0.03 s | 6.3 MB | under 0.01 s | 4.0 MB |
| encrypt 10 MB | 0.32 s | 21 MB | 0.01 s | 13 MB |
| encrypt 100 MB | 2.33 s | 21 MB | 0.13 s | 13 MB |
| decrypt 10 KB | 5.2 ms | 4.1 MB | 3.3 ms | 2.7 MB |
| decrypt 1 MB | 0.03 s | 4.1 MB | 0.01 s | 3.6 MB |
| decrypt 10 MB | 0.22 s | 4.1 MB | 0.01 s | 3.4 MB |
| decrypt 100 MB | 2.07 s | 4.1 MB | 0.16 s | 3.5 MB |

Memory stays the same for larger files. AES and SHA-1 use the processor's own instructions.

## Credit and license

git-crypt was designed and written by Andrew Ayer and its contributors. This port is a derived work under GPL-3.0-or-later, see `LICENSE`. The option parser derives from a file under the MIT license, whose notice is kept in `options.blood`.

## Questions

### Can git-crypt-blood replace git-crypt for real secrets?

No, do not use it for real secrets because this program has had no security audit, Blood is pre-alpha, and its cryptography library is young. It runs on macOS only, refuses files of 4 GiB or more, and has not been tested on Intel Macs, non-UTF-8 file names, or GPG keys with a passphrase or on a smartcard. Like git-crypt 0.8.0, it does not encrypt file names, sizes or commit messages, cannot revoke access for past versions, and does not implement rm-gpg-user, ls-gpg-users, refresh or status -z.

### Are git-crypt-blood repositories compatible with the original git-crypt?

Yes, it uses the same keys, encrypted files, .git-crypt directory and .gitattributes filters, so a repository created with either tool opens with the other. It uses macOS CommonCrypto for AES-256-CTR together with Blood's standard library for SHA-1, random numbers and constant-time comparison. Unlike git-crypt, a file that fails its integrity check outputs an error with no data written, and temporary files used for large inputs are encrypted with an in-memory key.

### How fast is git-crypt-blood compared to git-crypt 0.8.0?

In measurements by this project on an Apple M4 with output sent to /dev/null, encrypting 100 MB took 0.13 s and 13 MB peak memory versus 2.33 s and 21 MB for git-crypt 0.8.0. Decrypting 100 MB took 0.16 s and 3.5 MB versus 2.07 s and 21 MB, and memory stays the same for larger files. For 10 KB inputs, encrypting took 3.3 ms versus 6.4 ms and decrypting took 3.3 ms versus 5.2 ms.
