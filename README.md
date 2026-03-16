## Language learning tools

This is a personal project for now.

Feel free to look around, but be aware that I have not yet chosen a license. So this code is not currently being provided with rights to redistribute or create derivative works.

## Downloader CLI authentication

The `downloader` CLI now uses **Google OAuth2 (Authorization Code + PKCE)** for all authenticated calls to the YouTube Data API.

- **First-time setup**
  - Create an OAuth client in the Google Cloud Console (type: \"Desktop app\" / installed application) and obtain a **Client ID**.
  - Configure the following environment variables (for example in `.env` at the repo root):
    - `GOOGLE_CLIENT_ID` – your OAuth client ID.
    - `GOOGLE_REDIRECT_URI` – typically `http://127.0.0.1:51789/callback` or another loopback URL allowed for your client.
    - `GOOGLE_OAUTH_SCOPES` – space- or comma-separated scopes, e.g. `https://www.googleapis.com/auth/youtube.readonly`.
    - `GOOGLE_OAUTH_TOKEN_PATH` – where to store tokens, e.g. `data/google_oauth_tokens.json`.
    - `DATABASE_PATH` – path to the SQLite database, e.g. `data/youtube.db`.

- **Performing OAuth login**
  - Run:

    ```bash
    dart run downloader:downloader auth
    ```

  - The CLI will print an authorization URL. Open it in your browser, approve access, then paste the **full redirect URL** back into the CLI when prompted.
  - Tokens are stored on disk (by default at `data/google_oauth_tokens.json`) and will be refreshed automatically.

- **Using the downloader**
  - Initialize or migrate the database:

    ```bash
    dart run downloader:downloader init-db
    ```

  - Sync a channel, optionally downloading transcripts (requires OAuth to be configured and logged in):

    ```bash
    dart run downloader:downloader sync-channel --channel CHANNEL_ID_OR_URL --with-transcripts
    ```

The previous `YOUTUBE_API_KEY`-only mode is being phased out in favor of OAuth2-backed access.