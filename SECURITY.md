# security policy

## supported version

hiemal is `0.2.0-alpha` and still moving fast. Security fixes land on the
`main` branch; please reproduce issues there.

## reporting a vulnerability

Please report privately. **Do not open a public issue** with exploit
details or secrets:

- GitHub: use **Security → "Report a vulnerability"** (private advisory), or
- contact [@SnegOwo on GitHub](https://github.com/SnegOwo) privately, or
- email **[contact@sneg.dev](mailto:contact@sneg.dev)**.

I'll acknowledge reports as soon as I can. Please give a fix a reasonable
chance to land before disclosing it publicly.

## how updates work

Hiemal can install its own updates on Android. Before it does:

- it only downloads over https, from this repo's releases or
  `hiemal.vercel.app`
- the file has to match the SHA-256 published with the release, when there is one
- it has to be Hiemal, a newer version, and signed with the same key as the
  copy you already have

If any of that fails, nothing gets installed. Android checks the signature again
on its own. The app asks for the "install unknown apps" permission only when you
tap **Update now**, and you can take it back in Android's settings.

Found a way around this? That's exactly the kind of thing to report privately.

## secrets & credentials

- Hiemal ships public client ids for MyAnimeList and AniList. Neither needs a
  client secret, and no client secret is bundled in the app or release APKs.
- Tokens are stored in secure storage on the device, separately for each
  provider.
- Your year in anime loads YouTube's player when you reach the podium. YouTube
  sees the video and your IP address, not your account or list. The music button
  on its first page turns it off.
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
