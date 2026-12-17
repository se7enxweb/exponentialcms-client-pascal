# Owner checklist: Lazarus Online Package Manager (OPM)

The release workflow (`.github/workflows/release.yml`) turns every tag `v<version>` into a GitHub release with the
source archives; `exponentialcms_client-<version>.zip` is the one for the Online Package Manager (a folder
`exponentialcms_client/` with `exponentialcms_client.lpk` at its top). Free Pascal alone needs no registry: users take
the release or the repository and add `src` to the unit path. Delphi has no common registry to submit to (GetIt is
curated by Embarcadero and is not planned).

OPM has no self-service upload and no API: its maintainer adds a package by hand from a zip and a short description,
and updates it when asked. That request has to come from the owner's account.

**State (2026-12-17): waiting for the owner.** 0.0.1 and 0.0.2 are GitHub releases; the package is not in OPM yet.

## 1. The request

Post a new topic in the Lazarus forum (<https://forum.lazarus.freepascal.org>, a forum account is needed), board
**Packages and Libraries**, child board **Online Package Manager**, where the OPM maintainer takes new packages. Attach
nothing: link the release zip.

Subject: `OPM: new package exponentialcms_client`

```text
Hello,

please add the package exponentialcms_client to the Online Package Manager.

Name:          exponentialcms_client
Description:   Client of the Exponential CMS content REST API (/api/content/v1), generated from the
               kernel's headless contract (OpenAPI 3.1): records for the value types, a method per
               operation, typed exceptions with RFC 9457 problem details. fphttpclient + opensslsockets
               and fpjson; no other dependencies.
Category:      Internet, Network
Version:       0.0.2
License:       MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later (at the user's choice)
Author:        7x (se7enx.com)
Home page:     https://github.com/se7enxweb/exponentialcms-client-pascal
Download:      https://github.com/se7enxweb/exponentialcms-client-pascal/releases/download/v0.0.2/exponentialcms_client-0.0.2.zip
Lazarus:       2.2 and later, FPC 3.2 and later
Platforms:     Linux, macOS, Windows (HTTPS needs OpenSSL)
Update link:   https://github.com/se7enxweb/exponentialcms-client-pascal/releases/latest

Thank you.
```

## 2. After it is listed

1. Check it in Lazarus: Package, Online Package Manager, search `exponentialcms`, install, and build a project that
   uses `ExpCmsClient`.
2. Each later release: reply in the same topic (or issue) with the new version and its zip link, so the maintainer
   updates the entry. A version is never replaced; the next fix is the next version.
3. Optional: an OPM JSON update file in the repository lets OPM offer updates by itself; the maintainer says whether
   to set one up when the package is listed.
