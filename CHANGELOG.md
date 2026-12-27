# Changelog

## Unreleased

- Updated: The client is generated from the kernel's core contract at schema `2d23bd247fa3`: `RichText` carries its
  custom tags as data (`customTags`: name, attributes, text and the tags inside).
- Added: The generator knows a schema that holds a list of itself: `TExpRichTextCustomTag.Children` is an
  `IExpRichTextCustomTagList`, whose `Items` is a `TExpRichTextCustomTagArray`; `ExpRichTextCustomTagList` makes one.

## 0.0.2

- Updated: The client is generated from the kernel's core contract `share/api/exponential-core.openapi.json` (schema
  `32822b8b68a6`, published by se7enxweb/exponential since `d867300022`, before `da5fb4df49c5`), the read API with
  the editorial, media and access feature sets. The scripts take `CONTRACT=core|extended` (default core).
- Added: The operations of the editorial, media and access feature sets: drafts, versions, diff, locks, locations,
  translations, approval, scheduling, preview tokens, uploads, image aliases and focal points, access checks.
- Updated: `GET /resolve` takes `urlAlias`; `path` is deprecated and still accepted.
- Updated: `Content` is one object schema instead of an `allOf`, every cacheable GET takes `If-None-Match`, and
  eztags fields carry `<field>_tags`.
- Added: Every operation of the contract is generated, not only GET: POST, PUT, PATCH and DELETE, with the request
  body as an object of `TExp<Operation>Body` (a property per member, written as JSON once it is set). List
  parameters are dynamic arrays, sent comma separated; validation keywords, unions of several shapes and values of
  several types (as `IExpJson`) and path-level parameters are known to the generator.
- Added: `TExpClient.Resolve` sends the alias as `urlAlias` and as the deprecated `path` (a kernel before the 6.0.15
  contract knows only `path`).
- Updated: `ExpFieldAs` takes a `TExpContent` (and still a `TExpContentBase`): `Content` is a record of its own now.
  The transport sends the method and the body (fphttpclient and System.Net.HttpClient).
- Added: Tests: a POST with a JSON body, a POST without one, a comma separated list with a 403 problem, `/resolve`
  with `urlAlias` and `path`.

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
