# Authenticator: sign-in prompts, OAuth and IAP

## Contents

- What it does
- Where it goes
- Props
- Ref: signOut, dismissAll
- OAuth on both platforms
- IAP (Identity-Aware Proxy)
- Untrusted hosts
- How it relates to expo-arcgis's own credentials
- Example

## What it does

While it is mounted, `<Authenticator>` handles the app's authentication challenges and shows the
Toolkit's prompts:
- a username and password, for token-secured services and IWA servers;
- the portal's sign-in page in a browser, for a portal in `oAuthUserConfigurations`;
- the IAP sign-in, for a host in `iapConfigurations`;
- whether to trust a host whose certificate isn't trusted (always on Android; on iOS with
  `promptForUntrustedHosts`);
- which client certificate to use.

It shows nothing until a challenge comes, then prompts. It has no "sign in" function, and public
content (a public web map) never prompts: the OAuth page comes up when the app loads something from
the portal that needs a sign-in, such as a secured web map, layer or portal item. So:
- For "users sign in to see the org's maps", the Authenticator alone is enough: the secured map
  brings the sign-in page up.
- For an explicit Sign in button, before any secured content, use expo-arcgis's own
  `signInWithOAuth` (the `expo-arcgis` skill covers it). The credential it adds keeps working while
  the Authenticator is mounted. Tell the user which of the two you chose.

## Where it goes

Mount **one**, at the root of the app (the root layout in Expo Router), for as long as the app runs.
It renders no visible view of its own, so it can sit next to the navigator. It needs no provider
around it: not `MapSettings`, which is only one way of setting the API key. Don't mount one per
screen, and don't mount it only on a sign-in screen: challenges come from any screen that loads
secured content.

To keep sign-ins across launches, call expo-arcgis's `enablePersistentCredentialStore()` once at
startup, before secured content loads. It returns a `Promise<void>`.

## Props

| Prop | Type | Default | Platform |
|---|---|---|---|
| `oAuthUserConfigurations` | `OAuthUserConfiguration[]`: a challenge from one of these portals signs in with OAuth, any other with a username and password | | both |
| `iapConfigurations` | `IapConfiguration[]` | | both |
| `promptForUntrustedHosts` | `boolean`: asks whether to trust a host with an untrusted certificate | `false` | iOS (the Kotlin Toolkit always asks) |
| `setAsArcGISAuthenticationChallengeHandler` | `boolean`: handles token, OAuth and IAP challenges | `true` | both |
| `setAsNetworkAuthenticationChallengeHandler` | `boolean`: handles IWA logins, client certificates and untrusted hosts | `true` | both |

`OAuthUserConfiguration`:

| Field | Type | Default |
|---|---|---|
| `portalUrl` | `string`, such as `'https://www.arcgis.com'` | required |
| `clientId` | `string`: the client ID of the OAuth app registered on the portal | required |
| `redirectUrl` | `string`: a redirect URL registered on that OAuth app, such as `'my-app-auth://auth'` | required |
| `refreshTokenExpirationInterval` | `'default' \| 'maximum' \| { minutes: number }` | `'default'` |
| `refreshTokenExchangeInterval` | `'never' \| { minutes: number }` | `{ minutes: 1440 }` |
| `federatedTokenExpirationMinutes` | `number` | the server's |
| `showCancelButton` | `boolean` | `true` |
| `userInterfaceStyle` | `'unspecified' \| 'light' \| 'dark'` | `'unspecified'` |
| `prefersPrivateWebBrowserSession` | `boolean`: shares no cookies with other browsing | `false` |

## Ref: signOut, dismissAll

`useRef<AuthenticatorHandle>(null)`, passed as `ref`:
- `signOut(): Promise<void>`, the Toolkit's sign-out. It revokes the OAuth tokens, signs out of the
  IAPs (in a browser on Android), and clears both credential stores.
- `dismissAll(): Promise<void>` dismisses the prompts it shows, cancelling their challenges. It is
  Android only: on iOS it does nothing and warns once in development.

To sign out from a screen other than the root, keep the ref where the screen can reach it (a React
context, say).

## OAuth on both platforms

1. Register an OAuth app on the portal, and add a redirect URL with a scheme of its own (not the
   app's `scheme` from app.json), such as `my-app-auth://auth`.
2. Pass it in `oAuthUserConfigurations`, with the app's client ID and that `redirectUrl`.
3. Android: list the same URL in the toolkit plugin's `oAuthRedirectUris`, then rebuild. The Kotlin
   Toolkit's `AuthenticationActivity` receives the redirect. Without it, the browser can't come
   back to the app.
4. iOS needs nothing more: no URL scheme in Info.plist. There, the SDK presents the sign-in
   browser itself and receives the redirect.

```json
["expo-arcgis-toolkit", { "oAuthRedirectUris": ["my-app-auth://auth"] }]
```

## IAP (Identity-Aware Proxy)

For ArcGIS Enterprise behind a proxy such as Microsoft Entra application proxy. An
`IapConfiguration` is one of:
- the identity provider's endpoints: `{ authorizeUrl, tokenUrl, logoutUrl, clientId, redirectUrl, scopes, hostsBehindProxy, authorizationPromptType?, clientSecret?, iapClientId? }`;
- a Microsoft Entra tenant: `{ tenantId, clientId, redirectUrl, hostsBehindProxy, authorizationPromptType? }`.

`hostsBehindProxy` lists the hosts it signs in to. `authorizationPromptType` is `'noPrompt'`,
`'login'`, `'consent'` or `'selectAccount'`. As with OAuth, list each `redirectUrl` in the plugin's
`oAuthRedirectUris` for Android.

## Untrusted hosts

On iOS, App Transport Security rejects a host with an untrusted certificate before the SDK can ask.
To let `promptForUntrustedHosts` ask, allow the host in Info.plist first, through `ios.infoPlist`,
and keep `NSAllowsLocalNetworking` (see [config-plugin.md](config-plugin.md)).

## How it relates to expo-arcgis's own credentials

It takes the place of expo-arcgis's challenge handlers, and hands the challenges back when it
unmounts.
- While it is mounted, a login stored with `setTokenCredential`, and `setAllowUntrustedHosts`,
  don't apply. To keep using them, pass `setAsArcGISAuthenticationChallengeHandler={false}` (for
  `setTokenCredential`) or `setAsNetworkAuthenticationChallengeHandler={false}` (for
  `setAllowUntrustedHosts`).
- Credentials added with `signInWithOAuth`, `setAppCredential` or `setServiceCredential` keep
  working.

## Example

An Expo Router app with OAuth for ArcGIS Online, and a sign-out that any screen can call. The
Authenticator and its context live in `lib/`, outside `app/`, where Expo Router would take a file
for a route.

```tsx
// lib/auth.tsx
import { createContext, useContext, useRef, type PropsWithChildren } from 'react';
import { enablePersistentCredentialStore } from 'expo-arcgis';
import { Authenticator, type AuthenticatorHandle } from 'expo-arcgis-toolkit';

// Keeps the sign-ins across launches.
void enablePersistentCredentialStore();

const SignOutContext = createContext<() => Promise<void>>(async () => {});

/** Revokes the OAuth tokens and clears the credential stores. */
export const useSignOut = () => useContext(SignOutContext);

/** The app's one Authenticator, mounted around the whole app. */
export function AuthProvider({ children }: PropsWithChildren) {
  const authenticator = useRef<AuthenticatorHandle>(null);
  return (
    <SignOutContext.Provider value={async () => authenticator.current?.signOut()}>
      {children}
      <Authenticator
        ref={authenticator}
        oAuthUserConfigurations={[
          { portalUrl: 'https://www.arcgis.com', clientId: '<client id>', redirectUrl: 'my-app-auth://auth' },
        ]}
      />
    </SignOutContext.Provider>
  );
}
```

```tsx
// app/_layout.tsx
import { Stack } from 'expo-router';
import { AuthProvider } from '../lib/auth';

export default function RootLayout() {
  return (
    <AuthProvider>
      <Stack />
    </AuthProvider>
  );
}
```

```tsx
// app/settings.tsx
import { Button } from 'react-native';
import { useSignOut } from '../lib/auth';

export default function Settings() {
  const signOut = useSignOut();
  return <Button title="Sign out" onPress={() => void signOut()} />;
}
```

For Android, app.config.js lists the same redirect URL:
`['expo-arcgis-toolkit', { oAuthRedirectUris: ['my-app-auth://auth'] }]`.
