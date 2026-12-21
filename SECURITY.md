# security policy

## supported version

hiemal is `0.1.4-alpha` and still moving fast. Security fixes land on the
`main` branch; please reproduce issues there.

## reporting a vulnerability

Please report privately. **Do not open a public issue** with exploit
details or secrets:

- GitHub: use **Security → "Report a vulnerability"** (private advisory), or
- contact [@SnegOwo on GitHub](https://github.com/SnegOwo) privately, or
- email **[contact@sneg.dev](mailto:contact@sneg.dev)**.

I'll acknowledge reports as soon as I can. Please give a fix a reasonable
chance to land before disclosing it publicly.

## secrets & credentials

- Hiemal ships public client ids for MyAnimeList and AniList. Neither needs a
  client secret, and no client secret is bundled in the app or release APKs.
- Tokens are stored in secure storage on the device, separately for each
  provider.
- Optional developer overrides (`MAL_CLIENT_ID`, `MAL_CLIENT_SECRET`) belong in
  gitignored local env files (`assets/local/env.local`, `.env*`) — never in
  git, and never listed as a Flutter asset. A client secret is only needed
  when you register your own confidential `web` MAL app.
- If you commit a secret by accident, treat it as compromised:
  delete or rotate it in the MAL panel immediately, then tell us privately so
  the history can be cleaned.
- Never paste tokens, env files or personal list data into issues or PRs.
- Release APKs should be checked for stray env or keystore entries before
  publishing. Local signing material (`android/key.properties.file`,
  `android/app/hiemal-release.jks`, `android/local.properties`) is gitignored
  and must never be uploaded.
