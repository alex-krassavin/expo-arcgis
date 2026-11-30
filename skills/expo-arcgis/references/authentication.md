# Authentication

## Contents

- [Which mechanism](#which-mechanism)
- [User login with a token](#user-login-with-a-token)
- [OAuth sign-in](#oauth-sign-in)
- [App and per-service credentials](#app-and-per-service-credentials)
- [Keeping sign-ins across launches](#keeping-sign-ins-across-launches)
- [Sign out](#sign-out)
- [Untrusted hosts](#untrusted-hosts)

All functions are named exports of `expo-arcgis`.

## Which mechanism

| Need | Use |
|---|---|
| Basemaps, geocoding, routing, public content | an API key ([setup.md](setup.md#api-key-and-license)) |
| A user's secured services, username and password | `setTokenCredential` |
| A user's ArcGIS Online / Enterprise sign-in | `signInWithOAuth` |
| App-level access, no user | `setAppCredential` |
| A different login for one service | `setServiceCredential` |
| Prompts for whatever the content asks (sign-in, OAuth, certificates, trust) | the Toolkit's `<Authenticator>` (expo-arcgis-toolkit) |

## User login with a token

```text
setTokenCredential(username: string, password: string, tokenExpirationMinutes?: number): void
```

Stores the login once; the SDK's challenge handler mints a token for each secured resource that
asks for one. No service URL is needed. Call it once, after launch or when the user submits a login
form; mounting the secured layer afterwards (as below) keeps the order obvious.

```tsx
import { FeatureLayer, Map, MapView, setTokenCredential } from 'expo-arcgis';
import { useState } from 'react';
import { Button } from 'react-native';

export function SecuredLayer({ url, username, password }: { url: string; username: string; password: string }) {
  const [signedIn, setSignedIn] = useState(false);
  if (!signedIn) {
    return (
      <Button
        title="Sign in"
        onPress={() => {
          setTokenCredential(username, password);
          setSignedIn(true);
        }}
      />
    );
  }
  return (
    <Map basemap="arcGISStreets">
      <FeatureLayer url={url} />
      <MapView style={{ flex: 1 }} onMapLoadError={({ nativeEvent }) => console.warn(nativeEvent.message)} />
    </Map>
  );
}
```

Never hard-code a real user's password in the app; read it from your own login UI.

## OAuth sign-in

```text
signInWithOAuth(portalUrl: string, clientId: string, redirectUrl: string, openAuthSession?: OpenAuthSession): Promise<void>
```

`redirectUrl` must be registered on the OAuth app and use a scheme the app handles: set
`scheme: 'myapp'` in the app config for `myapp://auth`, and install `expo-web-browser`
(`npx expo install expo-web-browser`) for the Android callback below. On iOS the SDK presents the browser. On Android you must pass
`openAuthSession(authorizeUrl, redirectUrl)`, which opens the browser and resolves with the
redirect URL (or `null` if cancelled); without it the call throws.

```ts
import * as WebBrowser from 'expo-web-browser';
import { signInWithOAuth, type OpenAuthSession } from 'expo-arcgis';

const openAuthSession: OpenAuthSession = async (authorizeUrl, redirectUrl) => {
  const result = await WebBrowser.openAuthSessionAsync(authorizeUrl, redirectUrl);
  return result.type === 'success' ? result.url : null;
};

export async function signIn() {
  // Passing the callback on iOS too is harmless: iOS ignores it.
  await signInWithOAuth('https://www.arcgis.com', 'YOUR_CLIENT_ID', 'myapp://auth', openAuthSession);
}
```

After it resolves, secured web maps and layers from that portal load.

## App and per-service credentials

```ts
import { setAppCredential, setServiceCredential } from 'expo-arcgis';

export async function configureCredentials() {
  // App authentication: client id + secret, no user. Keep the secret off the device when you can.
  await setAppCredential('https://www.arcgis.com', 'YOUR_CLIENT_ID', 'YOUR_CLIENT_SECRET');
  // A dedicated login for one service; replaces an earlier credential for that URL.
  await setServiceCredential('https://example.com/arcgis/rest/services/Utilities/FeatureServer', 'editor', 'secret', 60);
}
```

## Keeping sign-ins across launches

```text
enablePersistentCredentialStore(options?: { access?: KeychainAccess; synchronizesWithiCloud?: boolean }): Promise<void>
```

Swaps the in-memory credential stores for persistent ones (the iOS keychain, Android's encrypted
storage). Await it once at start-up, before any secured content loads; credentials added later
(by any of the functions above or the Toolkit's `<Authenticator>`) survive restarts. Both options
are iOS only (`@platform ios`); `access` defaults to `'afterFirstUnlock'`.

```ts
import { enablePersistentCredentialStore } from 'expo-arcgis';

export async function bootstrapAuth() {
  await enablePersistentCredentialStore({ access: 'afterFirstUnlockThisDeviceOnly' });
}
```

## Sign out

- `signOut()`: revokes OAuth tokens, then clears the stored login and all cached credentials.
- `clearCredentialStore()`: removes every credential from both stores (persistent stores stay
  persistent, but empty). It does not revoke OAuth tokens on the server.

For a complete log-out with a persistent store, call `signOut()` (it revokes the OAuth tokens) and
then `clearCredentialStore()`. Remount maps that showed secured content (a new `key`) after
signing in or out.

expo-arcgis has no call that lists stored credentials. Keep your own "signed in" flag (for
example in expo-secure-store) next to the persistent store, or try to load the secured item and
treat `onMapLoadError` as signed out.

## Untrusted hosts

`setAllowUntrustedHosts(true)` trusts every TLS certificate, including self-signed ones. It is for
development and on-premises ArcGIS Enterprise only; never ship it enabled. On iOS, also add the host
to App Transport Security (`NSExceptionDomains` with `NSExceptionAllowsInsecureHTTPLoads`), which
otherwise rejects it first. `setAllowUntrustedHosts(false)` restores normal validation.
