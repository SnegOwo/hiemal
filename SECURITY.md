# security policy

## supported version

hiemal is `0.1.3-alpha` and still moving fast. Security fixes land on the
`main` branch; please reproduce issues there.

## reporting a vulnerability

Please report privately — **do not open a public issue** with exploit
details or secrets:

- GitHub: use **Security → "Report a vulnerability"** (private advisory)
  on this repository, or
- contact [@SnegOwo on GitHub](https://github.com/SnegOwo) privately, or
- email **[contact@sneg.dev](mailto:contact@sneg.dev)**.

You'll get an acknowledgement as soon as can be managed. Please give a
fix a reasonable chance to land before disclosing publicly.

## secrets & credentials

- Hiemal ships a **public, secretless** MyAnimeList client id. No MAL client
  secret is bundled in the app or in any release APK.
- Optional developer overrides (`MAL_CLIENT_ID`, `MAL_CLIENT_SECRET`) belong in
  gitignored local env files (`assets/local/env.local`, `.env*`) — never in
  git, and never listed as a Flutter asset. A client secret is only needed
  when you register your own confidential `web` MAL app.
- If you ever committed a secret by accident, treat it as compromised:
  delete or rotate it in the MAL panel immediately, then tell us privately so
  the history can be cleaned.
- The app itself stores MAL tokens in secure storage on-device.
- Release APKs should be checked for stray env/keystore entries before
  publishing; local signing material (`android/key.properties.file`,
  `android/app/hiemal-release.jks`, `android/local.properties`) is gitignored
  and must never be uploaded.
