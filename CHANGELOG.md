# Changelog

## 0.0.1

- Added: The Pascal client of the content REST API `/api/content/v1`, generated from the kernel's core contract
  (OpenAPI 3.1, schema da5fb4df49c5): a record and a decoder for every schema, an enum for every enumeration (an
  unknown value is `Unknown`), and a method of `TExpClient` with a parameter class for every operation.
- Added: Units in Delphi syntax for Free Pascal 3.2+ (`fphttpclient` with `opensslsockets`, `fpjson`) and Delphi
  (`System.Net.HttpClient`, `System.JSON`): the client language, image aliases and bearer token, the headers of the
  answer in `LastMeta`, an exception class per error answer with the RFC 9457 problem details and `Retry-After`,
  `EExpNotModified` for `IfNoneMatch`, and no redirects with a bearer token.
- Added: `ExpFieldAs`, which reads a field of a content as a value type of the contract.
- Added: The Lazarus package `exponentialcms_client.lpk`, for the Online Package Manager.
- Added: The example `children`, which lists the content below a location page by page.
- Added: CI validates the contract, checks that the generated client is current, runs the FPCUnit tests against a mock
  of the API with Free Pascal 3.2 on Linux, macOS and Windows, runs the example and builds the Lazarus package with
  `lazbuild`; the Contract workflow regenerates the client from the kernel's current contract and opens a pull
  request.
