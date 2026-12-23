// SPDX-License-Identifier: MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later
// SPDX-FileCopyrightText: 2026 7x (se7enx.com)

// The part every operation shares: the settings of a client, the address and headers of a request, the exchange
// (fphttpclient with opensslsockets on Free Pascal, System.Net.HttpClient on Delphi), the headers of the answer and
// the exceptions of the error answers.
unit ExpCmsTransport;

{$IFDEF FPC}{$mode delphi}{$H+}{$ENDIF}

interface

uses
  SysUtils, Classes, ExpCmsJson, ExpCmsModels;

const
  // The version of this client.
  ExpClientVersion = '0.0.2';
  // The User-Agent of every request unless TExpClientCore.UserAgent sets another.
  ExpDefaultUserAgent = 'exponentialcms-client-pascal/' + ExpClientVersion;

type
  // The headers of an answer.
  TExpMeta = record
    // The HTTP status; 0 before the first answer.
    Status: Integer;
    // ETag: give it as IfNoneMatch to get EExpNotModified while it is current.
    ETag: string;
    // X-Exponential-Schema: the schema hash of the contract the answer follows.
    SchemaHash: string;
    // X-Exponential-Cache-Tags: the cache tags of the answer, for purging.
    CacheTags: string;
    // X-Request-Id: the id the installation logged the request with.
    RequestId: string;
    // X-RateLimit-Remaining; -1 when the answer has none.
    RateLimitRemaining: Int64;
    // Retry-After in seconds; -1 when the answer has none.
    RetryAfter: Int64;
    // Whether the answer has an X-Exponential-Schema.
    function HasSchemaHash: Boolean;
    // Whether the answer follows the contract this client was generated from (ExpSchemaHash); False also when
    // the answer has no X-Exponential-Schema (see HasSchemaHash).
    function SchemaMatches: Boolean;
  end;

  // Every exception of the client.
  EExpError = class(Exception);

  // The request failed below HTTP (DNS, TCP, TLS, a broken answer); the message names the cause.
  EExpTransportError = class(EExpError);

  // A 2xx answer that is not what the contract says.
  EExpInvalidResponse = class(EExpError)
  public
    Body: string;
    Meta: TExpMeta;
  end;

  // An answer with an error status. Its class says which (EExpNotFound ...).
  EExpApiError = class(EExpError)
  public
    // The HTTP status.
    Status: Integer;
    // The problem details of the answer (RFC 9457), when HasProblem.
    Problem: TExpProblem;
    HasProblem: Boolean;
    // Retry-After in seconds (429, 503); -1 when the answer has none.
    RetryAfter: Int64;
    // The body of the answer.
    Body: string;
    // The headers of the answer.
    Meta: TExpMeta;
  end;
  EExpApiErrorClass = class of EExpApiError;

  // 304: the ETag given as IfNoneMatch is current.
  EExpNotModified = class(EExpApiError);
  // 400: a parameter is not valid.
  EExpBadRequest = class(EExpApiError);
  // 401: the key or token is not valid.
  EExpUnauthorized = class(EExpApiError);
  // 403: not allowed for this user.
  EExpForbidden = class(EExpApiError);
  // 404: not there, or not readable by this user.
  EExpNotFound = class(EExpApiError);
  // 406: the API cannot answer in JSON.
  EExpNotAcceptable = class(EExpApiError);
  // 429: over the rate limit; RetryAfter says when to try again.
  EExpRateLimited = class(EExpApiError);
  // The API is switched off on the installation (problem code disabled).
  EExpDisabled = class(EExpApiError);
  // 5xx: the installation failed.
  EExpServerError = class(EExpApiError);
  // Any other status that is not 2xx (a redirect, with a bearer token, is one).
  EExpUnexpectedStatus = class(EExpApiError);

  // The query parameters of a request.
  TExpQuery = record
    Names: array of string;
    Values: array of string;
    procedure Add(const AName, AValue: string);
    function Has(const AName: string): Boolean;
  end;

  // What the generated TExpClient is built on: the settings and the exchange.
  TExpClientCore = class
  private
    FBaseUrl: string;
    FLanguage: string;
    FImageAliases: string;
    FBearerToken: string;
    FUserAgent: string;
    FTimeoutMs: Integer;
    FLastMeta: TExpMeta;
    FLastBody: string;
    procedure Send(const AMethod, AUrl, ARequestBody: string; const AHeaderNames, AHeaderValues: array of string;
      out AStatus: Integer; out ABody: string; AResponseHeaders: TStrings);
  protected
    // One request of an operation: the method (GET, POST, PUT, PATCH, DELETE), the path segments below the base
    // URL (not encoded), the query, the request body (JSON; empty: none), If-None-Match, whether the operation
    // takes lang and imageAliases (the client's Language and ImageAliases are added when the query has none), and
    // If-Match (the ETag a write is about: 412 when it changed since; empty: none).
    // Gives the parsed answer or raises.
    function Execute(const AOperation, AMethod: string; const ASegments: array of string; const AQuery: TExpQuery;
      const ARequestBody, AIfNoneMatch: string; AAcceptsLanguage, AAcceptsImageAliases: Boolean;
      const AIfMatch: string = ''): IExpJson;
    // The exception of a 2xx answer that does not decode.
    function InvalidResponse(const AMessage: string): EExpInvalidResponse;
  public
    // A client of the API at ABaseUrl: https://www.example.com/api/content/v1.
    constructor Create(const ABaseUrl: string);
    property BaseUrl: string read FBaseUrl write FBaseUrl;
    // The translation every content operation reads (lang, eng-GB) unless a request sets its own; empty: the
    // siteaccess languages in order.
    property Language: string read FLanguage write FLanguage;
    // The image aliases every image field lists (imageAliases, comma separated) unless a request sets its own.
    property ImageAliases: string read FImageAliases write FImageAliases;
    // A personal API key (expk_..., scope read or graphql:read) or an OAuth2 access token, sent as
    // Authorization: Bearer. Empty: the requests run as the anonymous user. With a token, redirects are not
    // followed, so the token never goes to another host.
    property BearerToken: string read FBearerToken write FBearerToken;
    // The User-Agent of every request (ExpDefaultUserAgent).
    property UserAgent: string read FUserAgent write FUserAgent;
    // The longest wait for the server, in milliseconds; 0: the default of the HTTP library.
    property TimeoutMs: Integer read FTimeoutMs write FTimeoutMs;
    // The headers of the last answer, also of an error answer.
    property LastMeta: TExpMeta read FLastMeta;
  end;

// Percent-encodes everything but the unreserved characters of RFC 3986 (UTF-8).
function ExpPercentEncode(const AValue: string): string;

implementation

uses
{$IFDEF FPC}
  fphttpclient, opensslsockets;
{$ELSE}
  System.Net.HttpClient, System.Net.URLClient;
{$ENDIF}

function TExpMeta.HasSchemaHash: Boolean;
begin
  Result := SchemaHash <> '';
end;

function TExpMeta.SchemaMatches: Boolean;
begin
  Result := SchemaHash = ExpSchemaHash;
end;

procedure TExpQuery.Add(const AName, AValue: string);
var
  N: Integer;
begin
  N := Length(Names);
  SetLength(Names, N + 1);
  SetLength(Values, N + 1);
  Names[N] := AName;
  Values[N] := AValue;
end;

function TExpQuery.Has(const AName: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Names) do
    if Names[I] = AName then
      Exit(True);
  Result := False;
end;

function ExpPercentEncode(const AValue: string): string;
const
  Hex: array[0..15] of Char = ('0', '1', '2', '3', '4', '5', '6', '7', '8', '9', 'A', 'B', 'C', 'D', 'E', 'F');
var
{$IFDEF FPC}
  Bytes: string;
{$ELSE}
  Bytes: UTF8String;
{$ENDIF}
  I: Integer;
  B: Byte;
begin
{$IFDEF FPC}
  Bytes := AValue;
{$ELSE}
  Bytes := UTF8Encode(AValue);
{$ENDIF}
  Result := '';
  for I := 1 to Length(Bytes) do
  begin
    B := Ord(Bytes[I]);
    if AnsiChar(B) in ['A'..'Z', 'a'..'z', '0'..'9', '-', '.', '_', '~'] then
      Result := Result + Char(B)
    else
      Result := Result + '%' + Hex[B shr 4] + Hex[B and 15];
  end;
end;

constructor TExpClientCore.Create(const ABaseUrl: string);
begin
  inherited Create;
  FBaseUrl := ABaseUrl;
  FUserAgent := ExpDefaultUserAgent;
  FLastMeta.RateLimitRemaining := -1;
  FLastMeta.RetryAfter := -1;
end;

{$IFDEF FPC}

procedure TExpClientCore.Send(const AMethod, AUrl, ARequestBody: string; const AHeaderNames,
  AHeaderValues: array of string; out AStatus: Integer; out ABody: string; AResponseHeaders: TStrings);
var
  Http: TFPHTTPClient;
  Stream: TMemoryStream;
  Source: TStringStream;
  I: Integer;
begin
  Http := TFPHTTPClient.Create(nil);
  Stream := TMemoryStream.Create;
  Source := nil;
  try
    // A POST, PUT, PATCH or DELETE sends its body (none: Content-Length 0)
    if AMethod <> 'GET' then
    begin
      Source := TStringStream.Create(ARequestBody);
      Http.RequestBody := Source;
    end;
    // The token goes to the host of the base URL only: with one, a redirect is not followed.
    Http.AllowRedirect := FBearerToken = '';
    if FTimeoutMs > 0 then
      Http.IOTimeout := FTimeoutMs;
    for I := 0 to High(AHeaderNames) do
      Http.AddHeader(AHeaderNames[I], AHeaderValues[I]);
    // No allowed status codes: every status is an answer, read here.
    Http.HTTPMethod(AMethod, AUrl, Stream, []);
    AStatus := Http.ResponseStatusCode;
    SetLength(ABody, Stream.Size);
    if Stream.Size > 0 then
      Move(Stream.Memory^, ABody[1], Stream.Size);
    AResponseHeaders.Assign(Http.ResponseHeaders);
  finally
    Http.RequestBody := nil;
    Source.Free;
    Stream.Free;
    Http.Free;
  end;
end;

{$ELSE}

procedure TExpClientCore.Send(const AMethod, AUrl, ARequestBody: string; const AHeaderNames,
  AHeaderValues: array of string; out AStatus: Integer; out ABody: string; AResponseHeaders: TStrings);
var
  Http: THTTPClient;
  Response: IHTTPResponse;
  Stream: TBytesStream;
  Source: TStringStream;
  Headers: TNetHeaders;
  Header: TNameValuePair;
  I: Integer;
begin
  Http := THTTPClient.Create;
  Stream := TBytesStream.Create;
  Source := nil;
  try
    if AMethod <> 'GET' then
      Source := TStringStream.Create(ARequestBody, TEncoding.UTF8);
    // The token goes to the host of the base URL only: with one, a redirect is not followed.
    Http.HandleRedirects := FBearerToken = '';
    if FTimeoutMs > 0 then
    begin
      Http.ConnectionTimeout := FTimeoutMs;
      Http.ResponseTimeout := FTimeoutMs;
    end;
    SetLength(Headers, Length(AHeaderNames));
    for I := 0 to High(AHeaderNames) do
      Headers[I] := TNetHeader.Create(AHeaderNames[I], AHeaderValues[I]);
    Response := Http.Execute(AMethod, AUrl, Source, Stream, Headers);
    AStatus := Response.StatusCode;
    ABody := TEncoding.UTF8.GetString(Stream.Bytes, 0, Stream.Size);
    for Header in Response.Headers do
      AResponseHeaders.Add(Header.Name + ': ' + Header.Value);
  finally
    Source.Free;
    Stream.Free;
    Http.Free;
  end;
end;

{$ENDIF}

function ReadMeta(AStatus: Integer; AHeaders: TStrings): TExpMeta;
var
  I, Colon: Integer;
  Name, Value: string;
begin
  Result := Default(TExpMeta);
  Result.Status := AStatus;
  Result.RateLimitRemaining := -1;
  Result.RetryAfter := -1;
  for I := 0 to AHeaders.Count - 1 do
  begin
    Colon := Pos(':', AHeaders[I]);
    if Colon = 0 then
      Continue;
    Name := LowerCase(Trim(Copy(AHeaders[I], 1, Colon - 1)));
    Value := Trim(Copy(AHeaders[I], Colon + 1, MaxInt));
    if Name = 'etag' then
      Result.ETag := Value
    else if Name = 'x-exponential-schema' then
      Result.SchemaHash := Value
    else if Name = 'x-exponential-cache-tags' then
      Result.CacheTags := Value
    else if Name = 'x-request-id' then
      Result.RequestId := Value
    else if Name = 'x-ratelimit-remaining' then
      Result.RateLimitRemaining := StrToInt64Def(Value, -1)
    else if Name = 'retry-after' then
      Result.RetryAfter := StrToInt64Def(Value, -1);
  end;
end;

function TExpClientCore.InvalidResponse(const AMessage: string): EExpInvalidResponse;
begin
  Result := EExpInvalidResponse.Create(AMessage);
  Result.Body := FLastBody;
  Result.Meta := FLastMeta;
end;

function TExpClientCore.Execute(const AOperation, AMethod: string; const ASegments: array of string;
  const AQuery: TExpQuery; const ARequestBody, AIfNoneMatch: string; AAcceptsLanguage,
  AAcceptsImageAliases: Boolean; const AIfMatch: string): IExpJson;
var
  Query: TExpQuery;
  Url: string;
  I, Status: Integer;
  Names, Values: array of string;
  Body, Detail: string;
  Headers: TStringList;
  Meta: TExpMeta;
  Problem: TExpProblem;
  HasProblem: Boolean;
  ErrorClass: EExpApiErrorClass;
  LError: EExpApiError;

  procedure AddHeader(const AName, AValue: string);
  var
    N: Integer;
  begin
    N := Length(Names);
    SetLength(Names, N + 1);
    SetLength(Values, N + 1);
    Names[N] := AName;
    Values[N] := AValue;
  end;

begin
  // The address: the base URL, the path segments (each percent-encoded) and the query, with the client's
  // language and image aliases when the operation takes them and the request sets none.
  Url := FBaseUrl;
  while (Url <> '') and (Url[Length(Url)] = '/') do
    Delete(Url, Length(Url), 1);
  for I := Low(ASegments) to High(ASegments) do
    Url := Url + '/' + ExpPercentEncode(ASegments[I]);
  Query := AQuery;
  if AAcceptsLanguage and (FLanguage <> '') and not Query.Has('lang') then
    Query.Add('lang', FLanguage);
  if AAcceptsImageAliases and (FImageAliases <> '') and not Query.Has('imageAliases') then
    Query.Add('imageAliases', FImageAliases);
  for I := 0 to High(Query.Names) do
  begin
    if I = 0 then
      Url := Url + '?'
    else
      Url := Url + '&';
    Url := Url + ExpPercentEncode(Query.Names[I]) + '=' + ExpPercentEncode(Query.Values[I]);
  end;

  AddHeader('Accept', 'application/json, application/problem+json');
  if FUserAgent <> '' then
    AddHeader('User-Agent', FUserAgent)
  else
    AddHeader('User-Agent', ExpDefaultUserAgent);
  if FBearerToken <> '' then
    AddHeader('Authorization', 'Bearer ' + FBearerToken);
  if AIfNoneMatch <> '' then
    AddHeader('If-None-Match', AIfNoneMatch);
  if AIfMatch <> '' then
    AddHeader('If-Match', AIfMatch);
  if ARequestBody <> '' then
    AddHeader('Content-Type', 'application/json');
  // One request per connection: an answer without a length (304) ends when the server closes it.
  AddHeader('Connection', 'close');

  Headers := TStringList.Create;
  try
    try
      Send(AMethod, Url, ARequestBody, Names, Values, Status, Body, Headers);
    except
      on E: Exception do
        raise EExpTransportError.CreateFmt('%s: %s (%s)', [AOperation, E.Message, E.ClassName]);
    end;
    Meta := ReadMeta(Status, Headers);
  finally
    Headers.Free;
  end;
  FLastMeta := Meta;
  FLastBody := Body;

  if (Status >= 200) and (Status < 300) then
  begin
    try
      Result := ExpJsonParse(Body);
    except
      on E: EExpDecodeError do
        raise InvalidResponse(AOperation + ': ' + E.Message);
    end;
    Exit;
  end;

  // An error answer: its problem details when it has them.
  HasProblem := False;
  Problem := Default(TExpProblem);
  if Body <> '' then
    try
      Problem := ExpDecodeProblem(ExpJsonParse(Body), 'problem');
      HasProblem := True;
    except
      on EExpDecodeError do
        HasProblem := False;
    end;

  if HasProblem and (Problem.Code = TExpProblemCode.Disabled) then
    ErrorClass := EExpDisabled
  else
    case Status of
      304: ErrorClass := EExpNotModified;
      400: ErrorClass := EExpBadRequest;
      401: ErrorClass := EExpUnauthorized;
      403: ErrorClass := EExpForbidden;
      404: ErrorClass := EExpNotFound;
      406: ErrorClass := EExpNotAcceptable;
      429: ErrorClass := EExpRateLimited;
    else
      if Status >= 500 then
        ErrorClass := EExpServerError
      else
        ErrorClass := EExpUnexpectedStatus;
    end;

  Detail := '';
  if HasProblem then
  begin
    Detail := Problem.Title;
    if Problem.HasDetail then
      Detail := Detail + ': ' + Problem.Detail;
  end;
  LError := ErrorClass.CreateFmt('%s: HTTP %d %s', [AOperation, Status, Detail]);
  LError.Status := Status;
  LError.Problem := Problem;
  LError.HasProblem := HasProblem;
  LError.RetryAfter := Meta.RetryAfter;
  LError.Body := Body;
  LError.Meta := Meta;
  raise LError;
end;

end.
