// SPDX-License-Identifier: MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later
// SPDX-FileCopyrightText: 2026 7x (se7enx.com)

// The client against the mock of the API (tests/mock_server.py) at EXP_MOCK_URL (http://127.0.0.1:<port>); without
// it the client tests are skipped. The decoding of the fixtures (tests/fixtures, or EXP_FIXTURES) runs always.
unit exptests;

{$IFDEF FPC}{$mode delphi}{$H+}{$ENDIF}

interface

uses
  SysUtils, Classes, fpcunit, testregistry, ExpCmsJson, ExpCmsModels, ExpCmsTransport, ExpCmsClient;

type
  TExpClientTests = class(TTestCase)
  private
    function MockClient(out AClient: TExpClient): Boolean;
    function Fixture(const AName: string): IExpJson;
  published
    procedure TestVersionAndHeaders;
    procedure TestChildrenWithParametersAndDefaults;
    procedure TestRequestLanguageAndNotModified;
    procedure TestPathParametersAreEncoded;
    procedure TestResolveSearchAndDocument;
    procedure TestErrorAnswers;
    procedure TestPostWithAndWithoutBody;
    procedure TestTransportFailure;
    procedure TestDecodeFixtures;
    procedure TestNestedCustomTags;
    procedure TestPercentEncode;
  end;

implementation

function TExpClientTests.MockClient(out AClient: TExpClient): Boolean;
var
  Base: string;
begin
  AClient := nil;
  Base := GetEnvironmentVariable('EXP_MOCK_URL');
  Result := Base <> '';
  if Result then
    AClient := TExpClient.Create(Base + '/api/content/v1')
  else
    WriteLn('skipped ', TestName, ': EXP_MOCK_URL is not set');
end;

function TExpClientTests.Fixture(const AName: string): IExpJson;
var
  Dir, Text: string;
  Stream: TFileStream;
begin
  Dir := GetEnvironmentVariable('EXP_FIXTURES');
  if Dir = '' then
    Dir := 'tests' + PathDelim + 'fixtures';
  Stream := TFileStream.Create(IncludeTrailingPathDelimiter(Dir) + AName, fmOpenRead or fmShareDenyWrite);
  try
    SetLength(Text, Stream.Size);
    if Stream.Size > 0 then
      Stream.ReadBuffer(Text[1], Stream.Size);
  finally
    Stream.Free;
  end;
  Result := ExpJsonParse(Text);
end;

procedure TExpClientTests.TestVersionAndHeaders;
var
  Client: TExpClient;
  Version: TExpVersion;
  Meta: TExpMeta;
begin
  if not MockClient(Client) then
    Exit;
  try
    Client.Language := 'ger-DE';
    Version := Client.GetVersion;
    AssertEquals('api', Int64(1), Version.Api);
    AssertEquals('kernel', '6.0.15stable', Version.Kernel);
    AssertTrue('graphql enabled', Version.Graphql.Enabled);
    Meta := Client.LastMeta;
    AssertEquals('status', 200, Meta.Status);
    AssertEquals('etag', '"v1"', Meta.ETag);
    AssertEquals('cache tags', 'exp-schema, c57 l59', Meta.CacheTags);
    AssertEquals('request id', 'req-7', Meta.RequestId);
    AssertEquals('rate limit', Int64(99), Meta.RateLimitRemaining);
    AssertTrue('schema hash', Meta.HasSchemaHash);
    AssertTrue('schema matches', Meta.SchemaMatches);
  finally
    Client.Free;
  end;
end;

procedure TExpClientTests.TestChildrenWithParametersAndDefaults;
var
  Client: TExpClient;
  Params: TExpListChildrenParams;
  Page: TExpContentPage;
  Image: TExpImage;
  Related: TExpContentReferenceArray;
  Intro: TExpRichText;
begin
  if not MockClient(Client) then
    Exit;
  Params := TExpListChildrenParams.Create;
  try
    Client.Language := 'ger-DE';
    Client.ImageAliases := 'original,large';
    Client.BearerToken := 'expk_test';
    Params.Limit := 2;
    Params.Sort := TExpSort.Name;
    Params.Order := TExpOrder.Desc;
    Params.&Class := 'article,folder';
    Params.Depth := 2;
    try
      Page := Client.ListChildren(2, Params);
    except
      on E: EExpApiError do
        Fail(E.Message + ' ' + E.Body);
    end;
    AssertEquals('items', 2, Length(Page.Items));
    AssertEquals('total', Int64(42), Page.Total);
    AssertTrue('next cursor', Page.HasNextCursor);
    AssertEquals('next cursor', 'ZXhwOjk=', Page.NextCursor);
    AssertEquals('second', 'Second', Page.Items[1].Name);
    AssertFalse('no prev', Page.Links.HasPrev);

    AssertTrue('image', ExpFieldAs(Page.Items[0], 'image', Image));
    AssertTrue('image width', Image.HasWidth);
    AssertEquals('image width', Int64(800), Image.Width);
    AssertEquals('variation', 'large', Image.Variations[0].Alias);
    AssertTrue('focal point', Image.HasFocalPoint);
    AssertEquals('focal point', Int64(50), Image.FocalPoint.X);
    AssertFalse('alt is null', Image.HasAlt);
    AssertTrue('related', ExpFieldAs(Page.Items[0], 'related', Related));
    AssertEquals('related', Int64(62), Related[0].MainLocationId);
    AssertTrue('intro', ExpFieldAs(Page.Items[0], 'intro', Intro));
    AssertEquals('intro', 'Hi', Intro.Text);
    AssertFalse('empty', ExpFieldAs(Page.Items[0], 'empty', Image));
    AssertFalse('missing', ExpFieldAs(Page.Items[0], 'missing', Image));
  finally
    Params.Free;
    Client.Free;
  end;
end;

procedure TExpClientTests.TestRequestLanguageAndNotModified;
var
  Client: TExpClient;
  Params, Again: TExpGetContentParams;
  Content: TExpContent;
begin
  if not MockClient(Client) then
    Exit;
  Params := TExpGetContentParams.Create;
  Again := TExpGetContentParams.Create;
  try
    Client.Language := 'ger-DE';
    Params.Lang := 'eng-GB';
    Content := Client.GetContent(57, Params);
    AssertEquals('name', 'Hello', Content.Name);
    AssertTrue('location', Content.HasLocation);
    AssertEquals('location', Int64(59), Content.Location.Id);

    Again.IfNoneMatch := Client.LastMeta.ETag;
    try
      Client.GetContent(57, Again);
      Fail('no EExpNotModified');
    except
      on E: EExpNotModified do
      begin
        AssertEquals('status', 304, E.Status);
        AssertEquals('etag', '"v1"', E.Meta.ETag);
      end;
    end;
  finally
    Again.Free;
    Params.Free;
    Client.Free;
  end;
end;

procedure TExpClientTests.TestPathParametersAreEncoded;
var
  Client: TExpClient;
begin
  if not MockClient(Client) then
    Exit;
  try
    AssertEquals('id', Int64(57), Client.GetContentByRemoteId('a b/c').Id);
  finally
    Client.Free;
  end;
end;

procedure TExpClientTests.TestResolveSearchAndDocument;
var
  Client: TExpClient;
  Params: TExpSearchParams;
  Document: IExpJson;
begin
  if not MockClient(Client) then
    Exit;
  Params := TExpSearchParams.Create;
  try
    // the alias as urlAlias and as path (the mock wants both)
    AssertEquals('class', 'article', Client.Resolve('/about/company').ClassIdentifier);
    Params.ParentLocationId := 2;
    Params.Cursor := 'ZXhwOjk=';
    AssertEquals('items', 2, Length(Client.Search('hello world', Params).Items));
    Document := Client.GetOpenApiDocument;
    AssertEquals('openapi', '3.1.0', Document.Get('openapi').AsString);
  finally
    Params.Free;
    Client.Free;
  end;
end;

procedure TExpClientTests.TestPostWithAndWithoutBody;
var
  Client: TExpClient;
  Body: TExpEditorialDraftsCreateBody;
  Params: TExpEditorialDraftsCreateParams;
  Functions: TExpStringArray;
begin
  if not MockClient(Client) then
    Exit;
  Body := TExpEditorialDraftsCreateBody.Create;
  Params := TExpEditorialDraftsCreateParams.Create;
  try
    // a JSON body with the members that are set, and the ETag the program read as If-Match
    Body.FromVersion := 3;
    Body.Language := 'eng-GB';
    Params.IfMatch := '"c57-3"';
    AssertEquals('version', Int64(4), Client.EditorialDraftsCreate(57, Body, Params).Version);
    // a POST without a body
    AssertTrue('published', Client.EditorialDraftsPublish(57, 4).Status = TExpEditorialScheduleResultStatus.Published);
    // a list, comma separated, and a 403 problem
    Functions := nil;
    SetLength(Functions, 2);
    Functions[0] := 'content/read';
    Functions[1] := 'content/edit';
    try
      Client.AccessCheck(Functions);
      Fail('no EExpForbidden');
    except
      on E: EExpForbidden do
      begin
        AssertEquals('status', 403, E.Status);
        AssertTrue('code', E.Problem.Code = TExpProblemCode.Forbidden);
      end;
    end;
  finally
    Params.Free;
    Body.Free;
    Client.Free;
  end;
end;

procedure TExpClientTests.TestErrorAnswers;
var
  Client: TExpClient;
begin
  if not MockClient(Client) then
    Exit;
  try
    try
      Client.GetContent(999);
      Fail('no EExpNotFound');
    except
      on E: EExpNotFound do
      begin
        AssertEquals('status', 404, E.Status);
        AssertTrue('problem', E.HasProblem);
        AssertTrue('code', E.Problem.Code = TExpProblemCode.NotFound);
        AssertEquals('detail', 'No content 999', E.Problem.Detail);
        AssertEquals('request id', 'req-mock', E.Problem.RequestId);
      end;
    end;
    try
      Client.GetContent(429);
      Fail('no EExpRateLimited');
    except
      on E: EExpRateLimited do
        AssertEquals('retry after', Int64(30), E.RetryAfter);
    end;
    try
      Client.GetContent(400);
      Fail('no EExpBadRequest');
    except
      on E: EExpBadRequest do
        AssertTrue('unknown code', E.Problem.Code = TExpProblemCode.Unknown);
    end;
    try
      Client.GetContent(502);
      Fail('no EExpServerError');
    except
      on E: EExpServerError do
      begin
        AssertFalse('no problem', E.HasProblem);
        AssertEquals('body', '<h1>Bad gateway</h1>', E.Body);
      end;
    end;
    try
      Client.GetContent(500);
      Fail('no EExpInvalidResponse');
    except
      on E: EExpInvalidResponse do
        AssertEquals('body', '{"api":"one"}', E.Body);
    end;
  finally
    Client.Free;
  end;
end;

procedure TExpClientTests.TestTransportFailure;
var
  Client: TExpClient;
begin
  Client := TExpClient.Create('http://127.0.0.1:1/api/content/v1');
  try
    try
      Client.GetVersion;
      Fail('no EExpTransportError');
    except
      on E: EExpTransportError do
        AssertTrue('message', E.Message <> '');
    end;
  finally
    Client.Free;
  end;
end;

procedure TExpClientTests.TestDecodeFixtures;
var
  Content: TExpContent;
  Version: TExpVersion;
  Page: TExpContentPage;
begin
  Content := ExpDecodeContent(Fixture('content.json'), '$');
  AssertEquals('remote id', '9b47a1c2', Content.RemoteId);
  AssertEquals('languages', 2, Length(Content.Languages));
  AssertTrue('published', Content.HasPublished);
  Version := ExpDecodeVersion(Fixture('version.json'), '$');
  AssertTrue('graphql schema', Version.Graphql.HasSchemaHash);
  AssertEquals('graphql schema', '5070c75d4671', Version.Graphql.SchemaHash);
  Page := ExpDecodeContentPage(Fixture('page.json'), '$');
  AssertEquals('limit', Int64(2), Page.Limit);
  try
    ExpDecodeContent(ExpJsonParse('{"api":"one"}'), '$');
    Fail('no EExpDecodeError');
  except
    on E: EExpDecodeError do
      AssertTrue('names the place', Pos('$', E.Message) = 1);
  end;
  AssertTrue('unknown enum', ExpParseProblemCode('something_new') = TExpProblemCode.Unknown);
  AssertTrue('known enum', ExpParseProblemCode('rate_limited') = TExpProblemCode.RateLimited);
end;

procedure TExpClientTests.TestNestedCustomTags;
var
  Intro: TExpRichText;
  Factbox, Quote, Built: TExpRichTextCustomTag;
begin
  AssertTrue('intro', ExpFieldAs(ExpDecodeContent(Fixture('content.json'), '$'), 'intro', Intro));
  AssertEquals('custom tags', 1, Length(Intro.CustomTags));
  Factbox := Intro.CustomTags[0];
  AssertEquals('custom tag', 'factbox', Factbox.Name);
  AssertEquals('attribute', 'Facts', Factbox.Attributes[0].Value);
  AssertFalse('a null attribute value', Factbox.Attributes[1].HasValue);
  AssertEquals('tags in the tag', 1, Length(Factbox.Children.Items));
  Quote := Factbox.Children.Items[0];
  AssertEquals('the tag in the tag', 'quote', Quote.Name);
  AssertEquals('its text', 'Said', Quote.Text);
  AssertEquals('the tag two levels down', 'sub', Quote.Children.Items[0].Name);
  AssertEquals('a tag without tags', 0, Length(Quote.Children.Items[0].Children.Items));
  // A tag built from an array of tags
  Built := Default(TExpRichTextCustomTag);
  Built.Children := ExpRichTextCustomTagList(Intro.CustomTags);
  AssertEquals('a list made of an array', 'quote', Built.Children.Items[0].Children.Items[0].Name);
end;

procedure TExpClientTests.TestPercentEncode;
begin
  AssertEquals('encoded', 'a%20b%2Fc~-._', ExpPercentEncode('a b/c~-._'));
end;

initialization
  RegisterTest(TExpClientTests);
end.
