// SPDX-License-Identifier: MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later
// SPDX-FileCopyrightText: 2026 7x (se7enx.com)

// Lists the content below a location, page by page:
//
//   children https://www.example.com/api/content/v1 [location id, default 2] [language]
//
// A key in EXPONENTIAL_API_KEY is sent as the bearer token; without one the requests run as the anonymous user.
program children;

{$IFDEF FPC}{$mode delphi}{$H+}{$ENDIF}
{$APPTYPE CONSOLE}

uses
  SysUtils, ExpCmsJson, ExpCmsModels, ExpCmsTransport, ExpCmsClient;

var
  Client: TExpClient;
  Params: TExpListChildrenParams;
  Page: TExpContentPage;
  Item: TExpContent;
  Location: Int64;
begin
  if ParamCount < 1 then
  begin
    WriteLn('usage: children <base url> [location id] [language]');
    Halt(2);
  end;
  Location := 2;
  if ParamCount > 1 then
    Location := StrToInt64(ParamStr(2));
  Client := TExpClient.Create(ParamStr(1));
  Params := TExpListChildrenParams.Create;
  try
    if ParamCount > 2 then
      Client.Language := ParamStr(3);
    Client.BearerToken := GetEnvironmentVariable('EXPONENTIAL_API_KEY');
    Params.Limit := 50;
    repeat
      Page := Client.ListChildren(Location, Params);
      for Item in Page.Items do
        WriteLn(Item.Id, ' ', Item.Name, ' (', Item.ClassIdentifier, ')');
      if Page.HasNextCursor then
        Params.Cursor := Page.NextCursor;
    until not Page.HasNextCursor;
  except
    on E: EExpError do
    begin
      WriteLn(ErrOutput, E.ClassName, ': ', E.Message);
      ExitCode := 1;
    end;
  end;
  Params.Free;
  Client.Free;
end.
