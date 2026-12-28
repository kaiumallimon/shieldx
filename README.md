<div align="center">

<img src="assets/svgs/shieldx-mark.svg" width="96" alt="ShieldX logo" />

# ShieldX

**Your passwords and 2FA codes, encrypted on your device. Only your master password opens the vault.**

A local-first password manager with a built-in authenticator, written in Flutter with a Rust cryptographic core. No account is required: use it fully offline, or turn on optional encrypted sync to back up and restore your vault on a new phone. The sync server only ever stores the encrypted vault file — it never sees your passwords or your master password.

</div>

---

## Screenshots

| Onboarding | Welcome | Vault |
| :---: | :---: | :---: |
| <img src="docs/screenshots/onboarding-encrypted.png" width="240" alt="Onboarding: your vault, encrypted" /> | <img src="docs/screenshots/welcome.png" width="240" alt="Welcome: create account, sign in, or use offline" /> | <img src="docs/screenshots/vault.png" width="240" alt="Vault home" /> |

| Add password | Authenticator | Generator |
| :---: | :---: | :---: |
| <img src="docs/screenshots/add-password.png" width="240" alt="Add password entry" /> | <img src="docs/screenshots/authenticator.png" width="240" alt="Authenticator one-time codes" /> | <img src="docs/screenshots/generator-password.png" width="240" alt="Password generator" /> |

| Settings | Password health | Dark mode |
| :---: | :---: | :---: |
| <img src="docs/screenshots/settings-light.png" width="240" alt="Settings" /> | <img src="docs/screenshots/password-health.png" width="240" alt="Password health report" /> | <img src="docs/screenshots/settings-dark.png" width="240" alt="Settings in dark mode" /> |

More screens: [onboarding — fingerprint](docs/screenshots/onboarding-fingerprint.png) · [onboarding — sync](docs/screenshots/onboarding-sync.png) · [create account](docs/screenshots/create-account.png) · [empty vault](docs/screenshots/vault-empty.png) · [passphrase generator](docs/screenshots/generator-passphrase.png) · [PIN generator](docs/screenshots/generator-pin.png) · [add code](docs/screenshots/add-code.png) · [sync settings](docs/screenshots/settings-sync.png) · [change master password](docs/screenshots/change-master-password.png) · [clipboard picker](docs/screenshots/clipboard-picker.png) · [auto-lock picker](docs/screenshots/auto-lock-picker.png) · [about](docs/screenshots/about-dark.png) · [unlock](docs/screenshots/unlock-dark.png)

## Features

### Vault
- Password entries with title, username, password, URL, category, favourite flag, and notes.
- Search, category filters (Personal, Work, Finance, Social, Shopping, Other), and a favourites filter.
- Site favicons fetched from the site itself and cached on disk — no third-party favicon service ever learns which sites are in your vault.
- Paginated rendering, swipe actions, and a grouped-card list designed after iOS.

### Built-in authenticator (2FA)
- TOTP one-time codes (RFC 6238, 30-second window, 6 digits) generated inside the Rust core; the secret never leaves it.
- Add codes by scanning an `otpauth://` QR code or pasting the secret.
- Live pie countdown that turns red in the last 5 seconds, tap to copy, search and category filters.
- One shared ticker for all rows and lazy list rendering, so a long code list stays smooth and cheap on battery.

### Generator
- Passwords, passphrases, and PINs generated with a secure RNG in Rust.
- Length/word/digit controls, character-class toggles, exclude-ambiguous and avoid-repeats options, separator and capitalisation for passphrases.
- Entropy and strength readout, in-memory history of the last generated values, and save-to-vault.

### Security
- **Argon2id** key derivation (64 MiB, 3 iterations) and **XChaCha20-Poly1305** authenticated encryption, implemented in a Rust core via `flutter_rust_bridge`.
- A random vault key is wrapped by your master-password-derived key, so changing the master password re-wraps the key instead of re-encrypting everything.
- **Fingerprint unlock**: the master password is kept in the Android Keystore / iOS Keychain and released only after a successful biometric check.
- **Auto-lock** after 1, 5, 15, or 30 minutes of inactivity (or never), plus optional lock-on-background.
- **Clipboard auto-clear** after 15, 30, or 60 seconds — only if the clipboard still holds the copied secret, and it survives closing the sheet you copied from.
- **Password health** report: weak and reused passwords, analysed entirely on-device.
- Encrypted export/import with validation in Rust before anything is replaced, atomic file replacement, and biometric reset on import.
- Android backups and cleartext traffic are disabled.

### Optional encrypted sync
- Create an account with email + master password, sign in on a new phone, and restore your vault.
- The client derives a separate auth key from your master password in Rust; the master password itself never leaves the device.
- The server (Cloudflare Worker + D1, in [`server/`](server/)) stores only encrypted vault blobs, keeps the last 20 versions, and supports **version history restore**.
- Change master password, sign out, and delete account (server and local data) are all supported, with rollback if either side of a password change fails.
- **There is no password recovery.** If you forget your master password, the vault cannot be opened — by design.

### Design
- iOS-inspired, solid surfaces, no backdrop blur anywhere — scrolling stays smooth.
- Light, dark, and system appearance with preview cards.
- Bundled offline fonts (Newsreader, Inter, JetBrains Mono); nothing is fetched at runtime.
- Adaptive Android icon (circle, squircle, teardrop launchers) and full iOS icon set.

## How it works

```
┌─────────────────────────────┐        ┌──────────────────────────────┐
│  Flutter UI (Dart)          │        │  Sync server (optional)      │
│  BLoC · clean architecture  │  HTTPS │  Cloudflare Worker + D1      │
│                             │ ─────► │  stores encrypted blobs only │
│  Rust core                  │        │  last 20 versions kept       │
│  Argon2id · XChaCha20-Poly… │        └──────────────────────────────┘
│  TOTP · generator · vault   │
└─────────────────────────────┘
```

- The vault is a single encrypted file in the app's private storage. Plaintext entries exist only in memory while unlocked.
- Sync uploads the encrypted file with optimistic versioning; a newer server version is pulled and validated before it replaces the local copy.
- Auth uses short-lived JWT access tokens and rotating, hashed refresh tokens. The server hashes the client-derived auth key with PBKDF2 and never receives the master password.

## Project structure

```
lib/
  core/            theme, router, shared widgets, security helpers
  features/
    vault/         entries, gate (onboarding/welcome/unlock), BLoC
    totp/          authenticator UI
    generator/     password/passphrase/PIN generator
    health/        password health report
    settings/      settings, appearance, security options
    sync/          encrypted sync client
  src/rust/        generated flutter_rust_bridge bindings
rust/              Rust core: vault crypto, TOTP, generator
server/            Cloudflare Worker + D1 sync backend
assets/svgs/       ShieldX logo mark and app icon source
docs/screenshots/  screenshots used in this README
tool/              icon generation scripts
```

## Getting started

### Prerequisites
- Flutter (stable) with Android and/or iOS toolchains
- Rust toolchain (`cargo`) — the Rust core is built through `flutter_rust_bridge`

### Run

Sync configuration is read at compile time from a local `.env` file (never committed):

```bash
cp .env.example .env
flutter pub get
flutter run --dart-define-from-file=.env
```

In VS Code, the included launch configuration already passes `--dart-define-from-file=.env`, so F5 just works.

> Building without `--dart-define-from-file=.env` produces an app with empty sync configuration. Offline use is unaffected.

### Sync server

The backend lives in [`server/`](server/) — a Cloudflare Worker with a D1 database. See [`server/README.md`](server/README.md) for deployment. Secrets are provided through the environment (`JWT_SECRET` as a Worker secret); nothing secret is committed.

## Security notes

- ShieldX protects your vault file if it leaks. It cannot protect an unlocked device or a device with malware.
- A forgotten master password means an unrecoverable vault. Keep it somewhere safe.
- Clipboard auto-clear runs in-app; if the OS kills the app before the timer fires, the clipboard is not cleared.
- Found a security issue? Please open an issue describing it without including any real secrets.

## Roadmap

- [ ] Android autofill service
- [ ] Import from other password managers (CSV)
- [ ] Entry timestamps and old-password warnings
- [ ] Release signing and store listings

## License

No license has been chosen yet. All rights reserved until one is added.
