# exponentialcms-client (Pascal)

The Free Pascal and Delphi client of the [Exponential](https://github.com/se7enxweb/exponential) content REST API
(`/api/content/v1`), generated from the kernel's headless contract: the OpenAPI 3.1 document every installation serves
at `/api/openapi.json` and the kernel keeps as `share/api/exponential-core.openapi.json` (copied to `schema/`, with
its source commit and schema hash in `schema/SOURCE.json`).

Plain units in Delphi syntax: records for the value types (managed by the compiler, nothing to free), one method of
`TExpClient` per operation, an exception class per error answer with the RFC 9457 problem details, and a
reference-counted `IExpJson` for the fields of a content. On Free Pascal the requests go through `fphttpclient` with
`opensslsockets` (HTTPS through the system's OpenSSL) and the answers through `fpjson`; on Delphi through
`System.Net.HttpClient` and `System.JSON`.

Nothing in `src/ExpCmsModels.pas` and `src/ExpCmsClient.pas` is written by hand: `scripts/generate.sh` generates them
from the contract, and CI fails when the committed code differs from what the contract generates. The Contract
workflow takes the kernel's current contract every day, validates it as OpenAPI 3.1, regenerates the client and opens
a pull request.

## Install

Free Pascal 3.2 or later, tested in CI on Linux, macOS and Windows; the Lazarus package builds with `lazbuild`.

- **Lazarus**: open `exponentialcms_client.lpk` (Package, Open Package File), compile it, and add
  `exponentialcms_client` to the required packages of your project. The package will also be in the Online Package
  Manager.
- **Free Pascal alone**: take the source of a release
  ([GitHub releases](https://github.com/se7enxweb/exponentialcms-client-pascal/releases), or
  `git clone --branch v0.0.1 https://github.com/se7enxweb/exponentialcms-client-pascal`) and add its `src` to the unit
  path: `fpc -Mdelphi -Fuexponentialcms-client-pascal/src yourprogram.lpr`.
- **Delphi** (10.3 or later): add the four units of `src` to the project or its search path. See
  [Delphi](#delphi).

HTTPS needs OpenSSL on Free Pascal: `libssl` of the system on Linux and macOS, the OpenSSL DLLs beside the program on
Windows.

## Use

```pascal
uses
  SysUtils, ExpCmsJson, ExpCmsModels, ExpCmsTransport, ExpCmsClient;

var
  Client: TExpClient;
  Params: TExpListChildrenParams;
  Page: TExpContentPage;
  Item: TExpContent;
  Image: TExpImage;
begin
  Client := TExpClient.Create('https://www.example.com/api/content/v1');
  Params := TExpListChildrenParams.Create;
  try
    Client.Language := 'eng-GB';
    Client.BearerToken := GetEnvironmentVariable('EXPONENTIAL_API_KEY');
    Params.Limit := 10;
    Params.Sort := TExpSort.Published;
    Page := Client.ListChildren(2, Params);
    for Item in Page.Items do
    begin
      WriteLn(Item.Id, ' ', Item.Name, ' (', Item.ClassIdentifier, ')');
      if ExpFieldAs(Item, 'image', Image) and Image.HasUrl then
        WriteLn('  image ', Image.Url);
    end;

    try
      WriteLn(Client.GetContent(57).Name);
    except
      on E: EExpNotFound do
        WriteLn('not there, or not readable');
    end;
  finally
    Params.Free;
    Client.Free;
  end;
end.
```

- Every operation of the contract is a method of `TExpClient`: the required parameters are arguments, the optional
  ones an object of the operation's parameter class (`TExpListChildrenParams` ...; `nil` for none, the caller frees
  it): `Limit`, `Offset`, `Cursor`, `Sort`, `Order`, `Lang`, `ImageAliases`, `IfNoneMatch`, `&Class` ... A value is
  sent once it is set (`HasLimit`).
- A method gives a record of `ExpCmsModels` (`TExpContent`, `TExpContentPage`, `TExpVersion` ...). A value the
  contract lets be null or absent has a `Has...` flag beside it (`HasUrl`, `HasLocation`); an array is empty and a
  JSON value `nil` instead. An enum value this client does not know yet is `Unknown`.
- `LastMeta` holds the headers of the last answer: `ETag`, `SchemaHash` (`X-Exponential-Schema`), `CacheTags`,
  `RequestId`, `RateLimitRemaining` and `RetryAfter` (`-1` when absent).
- The client takes the base URL; `Language` and `ImageAliases` apply to every request that does not set its own,
  `BearerToken` is a personal API key (`expk_...`) or an OAuth2 access token (without one the requests run as the
  anonymous user), and `UserAgent` and `TimeoutMs` complete the settings.
- An error answer raises an `EExpApiError` of its own class: `EExpNotFound`, `EExpUnauthorized`, `EExpForbidden`,
  `EExpBadRequest`, `EExpRateLimited`, `EExpDisabled`, `EExpServerError`, `EExpNotModified` (304 to `IfNoneMatch`)
  ...; it carries `Status`, the problem details in `Problem` (`Code`, `Title`, `Detail`, `RequestId`) when
  `HasProblem`, `RetryAfter`, `Body` and `Meta`. A failure below HTTP is `EExpTransportError`, a 2xx answer that is
  not what the contract says `EExpInvalidResponse`; all are `EExpError`. With a bearer token, redirects are not
  followed, so the token never goes to another host (a 3xx is `EExpUnexpectedStatus`).
- The fields of a content are an `IExpJson` object keyed by the attribute identifier; `ExpFieldAs(Item, 'image',
  Image)` reads one as a value type of the contract (`TExpImage`, `TExpRichText`, `TExpPrice`,
  `TExpContentReferenceArray` ...) or as a `string`, `Int64`, `Double` or `Boolean`, and is `False` when the field is
  absent or null.
- A `TExpClient` is not thread-safe; give each thread its own.

The example lists the content below a location, page by page:

```sh
fpc -Mdelphi -Fusrc -FEbuild examples/children.lpr
build/children https://www.example.com/api/content/v1 2 eng-GB
```

Every answer carries the server's schema hash (`X-Exponential-Schema`); `LastMeta.SchemaMatches` compares it with
`ExpSchemaHash`, the hash this client was generated from, to know when the client should be regenerated.

### Delphi

The units are written in Delphi syntax (`{$mode delphi}` on Free Pascal) and switch with `{$IFDEF FPC}` in the two
hand-written ones: `ExpCmsJson` uses `System.JSON` instead of `fpjson`, and `ExpCmsTransport` uses `THTTPClient` of
`System.Net.HttpClient` instead of `fphttpclient` (with `HandleRedirects` off when a token is set). CI builds and tests
with Free Pascal only; the Delphi branches follow Delphi 10.3 and later and are not tested in CI. A change to one
transport or JSON branch has to be made in the other as well.

## Tests

`tests/runtests.lpr` runs the FPCUnit tests of `tests/exptests.pas`: the decoding of the fixtures, and the client
against a mock of the API:

```sh
python3 tests/mock_server.py mock-port.txt &
mkdir -p build/units
fpc -Mdelphi -Fusrc -Futests -FUbuild/units -FEbuild tests/runtests.lpr
EXP_MOCK_URL=http://127.0.0.1:$(cat mock-port.txt) build/runtests
```

CI runs them with Free Pascal 3.2 on Linux, macOS and Windows, runs the example against the mock, and builds the
Lazarus package with `lazbuild`.

## Your own classes

This client covers the kernel's core contract: the operations and value types every installation has. A class's
content comes as `TExpContent` with its fields as JSON values. For typed records of your site's own classes, point the
generator at its document: `scripts/generate.sh` with `schema/exponential-core.openapi.json` replaced by
`https://www.example.com/api/openapi.json`.

## Other clients

The same contract, generated for other platforms. The contract itself is described in the
[headless guides](https://github.com/se7enxweb/exponential/tree/main/doc/eng-us/headless) and on
[eZpedia](https://ezpedia.exponential.earth/en/exp/headless).

- Go: [github.com/se7enxweb/exponentialcms-client-go](https://pkg.go.dev/github.com/se7enxweb/exponentialcms-client-go)
- TypeScript: [@exponentialcms/client-typescript](https://www.npmjs.com/package/@exponentialcms/client-typescript) on npm
- Python: [exponentialcms-client](https://pypi.org/project/exponentialcms-client/) on PyPI
- Dart and Flutter: [exponentialcms_client](https://pub.dev/packages/exponentialcms_client) on pub.dev
- PHP: [se7enxweb/exponentialcms-client-php](https://packagist.org/packages/se7enxweb/exponentialcms-client-php) on Packagist
- Swift and Objective-C: [exponentialcms-client-swift](https://swiftpackageindex.com/se7enxweb/exponentialcms-client-swift) for Swift Package Manager
- C++/Qt (KDE): [exponentialcms-client-qt](https://github.com/se7enxweb/exponentialcms-client-qt)
- Vala/GObject (GNOME): [exponentialcms-client-vala](https://github.com/se7enxweb/exponentialcms-client-vala)
- Haiku: [exponentialcms-client-haiku](https://github.com/se7enxweb/exponentialcms-client-haiku), native C++ on the Network Kit
- Amiga: [exponentialcms-client-amiga](https://github.com/se7enxweb/exponentialcms-client-amiga), AmigaOS 3.x, 4.x and MorphOS
- A Flutter reader app built on the Dart client: [exponentialcms-example-flutter](https://github.com/se7enxweb/exponentialcms-example-flutter)

## Versions

The first version is 0.0.1 (`ExpClientVersion` in `src/ExpCmsTransport.pas` and the version of
`exponentialcms_client.lpk`). A version is a tag `v<version>` on `main` with a GitHub release; a published version is
never changed or replaced. Free Pascal 3.2 is the oldest supported release.

## Licensing

MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later, at your choice. See [LICENSING.md](LICENSING.md).
