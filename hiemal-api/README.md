# hiemal-api

Local HTTP API used by Hiemal for MyAnimeList data that the official API does
not expose. The app runs it in-process on port 8080. `hiemal_commons` holds
the shared response models.

Run it on its own:

```bash
dart run bin/hiemal_api.dart
```
