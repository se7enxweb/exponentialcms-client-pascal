// SPDX-License-Identifier: MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later
// SPDX-FileCopyrightText: 2026 7x (se7enx.com)

// The JSON values of the answers: IExpJson, a reference-counted view of a parsed document (fpjson on Free Pascal,
// System.JSON on Delphi), and the checks the generated decoders use. A value keeps its whole document alive, so a
// content's Fields can be read for as long as the content is kept.
unit ExpCmsJson;

{$IFDEF FPC}{$mode delphi}{$H+}{$ENDIF}

interface

uses
  SysUtils;

type
  // A JSON value that is not what the contract says, or text that is not JSON.
  EExpDecodeError = class(Exception);

  TExpJsonKind = (jkNull, jkBoolean, jkNumber, jkString, jkArray, jkObject);

  IExpJson = interface
    ['{6F0C2B0A-6B7E-4E36-9C55-2B7C9D2E4A11}']
    function Kind: TExpJsonKind;
    function IsNull: Boolean;
    // A number without a fraction or an exponent.
    function IsInteger: Boolean;
    // The items of an array, the members of an object; 0 for the rest.
    function Count: Integer;
    // The item of an array or the value of the member of an object at AIndex (0 based).
    function Item(AIndex: Integer): IExpJson;
    // The name of the member of an object at AIndex.
    function Key(AIndex: Integer): string;
    // The member AName of an object; nil when it is absent or this is not an object.
    function Get(const AName: string): IExpJson;
    function AsString: string;
    function AsInt64: Int64;
    function AsFloat: Double;
    function AsBoolean: Boolean;
    // The value as JSON text.
    function ToJson: string;
  end;

// Parses JSON text (UTF-8 on Free Pascal). Raises EExpDecodeError when it is not JSON.
function ExpJsonParse(const AText: string): IExpJson;

// Whether a value is there and not null.
function ExpPresent(const AValue: IExpJson): Boolean;
// The member AName of the fields object of a content, nil when it is absent or null.
function ExpFieldValue(const AFields: IExpJson; const AName: string): IExpJson;

// The checks of the decoders: each raises EExpDecodeError naming AWhere when the value is not of its type.
procedure ExpExpectObject(const AValue: IExpJson; const AWhere: string);
procedure ExpExpectArray(const AValue: IExpJson; const AWhere: string);
procedure ExpMissing(const AWhere, AName: string);
function ExpAsString(const AValue: IExpJson; const AWhere: string): string;
function ExpAsInt64(const AValue: IExpJson; const AWhere: string): Int64;
function ExpAsFloat(const AValue: IExpJson; const AWhere: string): Double;
function ExpAsBoolean(const AValue: IExpJson; const AWhere: string): Boolean;
// true or false, as a query parameter.
function ExpBoolText(AValue: Boolean): string;

// The writers of a request body: a string as a JSON string, a number as JSON, and the members of an object.
function ExpJsonString(const AValue: string): string;
function ExpJsonFloat(AValue: Double): string;
function ExpJsonStrings(const AValues: array of string): string;
function ExpJsonInt64s(const AValues: array of Int64): string;
// Adds "AName": AJson to the members of an object (AMembers is the text between the braces).
procedure ExpJsonMember(var AMembers: string; const AName, AJson: string);

// The values of a list parameter, comma separated (style form, explode false).
function ExpJoinStrings(const AValues: array of string): string;
function ExpJoinInt64s(const AValues: array of Int64): string;

implementation

uses
{$IFDEF FPC}
  fpjson, jsonparser;
{$ELSE}
  System.JSON;
{$ENDIF}

type
{$IFDEF FPC}
  TExpJsonData = TJSONData;
{$ELSE}
  TExpJsonData = TJSONValue;
{$ENDIF}

  // Owns the parsed document; every node keeps it alive.
  TExpJsonDocument = class(TInterfacedObject)
  private
    FData: TExpJsonData;
  public
    constructor Create(AData: TExpJsonData);
    destructor Destroy; override;
  end;

  TExpJsonNode = class(TInterfacedObject, IExpJson)
  private
    FDocument: IInterface;
    FData: TExpJsonData;
  public
    constructor Create(const ADocument: IInterface; AData: TExpJsonData);
    function Kind: TExpJsonKind;
    function IsNull: Boolean;
    function IsInteger: Boolean;
    function Count: Integer;
    function Item(AIndex: Integer): IExpJson;
    function Key(AIndex: Integer): string;
    function Get(const AName: string): IExpJson;
    function AsString: string;
    function AsInt64: Int64;
    function AsFloat: Double;
    function AsBoolean: Boolean;
    function ToJson: string;
  end;

constructor TExpJsonDocument.Create(AData: TExpJsonData);
begin
  inherited Create;
  FData := AData;
end;

destructor TExpJsonDocument.Destroy;
begin
  FData.Free;
  inherited Destroy;
end;

constructor TExpJsonNode.Create(const ADocument: IInterface; AData: TExpJsonData);
begin
  inherited Create;
  FDocument := ADocument;
  FData := AData;
end;

function TExpJsonNode.IsNull: Boolean;
begin
  Result := Kind = jkNull;
end;

{$IFDEF FPC}

function TExpJsonNode.Kind: TExpJsonKind;
begin
  case FData.JSONType of
    jtBoolean: Result := jkBoolean;
    jtNumber: Result := jkNumber;
    jtString: Result := jkString;
    jtArray: Result := jkArray;
    jtObject: Result := jkObject;
  else
    Result := jkNull;
  end;
end;

function TExpJsonNode.IsInteger: Boolean;
begin
  Result := (FData is TJSONNumber) and (TJSONNumber(FData).NumberType <> ntFloat);
end;

function TExpJsonNode.Count: Integer;
begin
  if (FData is TJSONArray) or (FData is TJSONObject) then
    Result := FData.Count
  else
    Result := 0;
end;

function TExpJsonNode.Item(AIndex: Integer): IExpJson;
begin
  Result := TExpJsonNode.Create(FDocument, FData.Items[AIndex]);
end;

function TExpJsonNode.Key(AIndex: Integer): string;
begin
  Result := TJSONObject(FData).Names[AIndex];
end;

function TExpJsonNode.Get(const AName: string): IExpJson;
var
  Member: TJSONData;
begin
  Result := nil;
  if not (FData is TJSONObject) then
    Exit;
  Member := TJSONObject(FData).Find(AName);
  if Member <> nil then
    Result := TExpJsonNode.Create(FDocument, Member);
end;

function TExpJsonNode.AsString: string;
begin
  Result := FData.AsString;
end;

function TExpJsonNode.AsInt64: Int64;
begin
  Result := FData.AsInt64;
end;

function TExpJsonNode.AsFloat: Double;
begin
  Result := FData.AsFloat;
end;

function TExpJsonNode.AsBoolean: Boolean;
begin
  Result := FData.AsBoolean;
end;

function TExpJsonNode.ToJson: string;
begin
  Result := FData.AsJSON;
end;

function ParseDocument(const AText: string): TExpJsonData;
begin
  Result := GetJSON(AText, True);
end;

{$ELSE}

function TExpJsonNode.Kind: TExpJsonKind;
begin
  // TJSONNumber is a TJSONString: test it first.
  if FData is TJSONNumber then
    Result := jkNumber
  else if FData is TJSONString then
    Result := jkString
  else if FData is TJSONBool then
    Result := jkBoolean
  else if FData is TJSONArray then
    Result := jkArray
  else if FData is TJSONObject then
    Result := jkObject
  else
    Result := jkNull;
end;

function TExpJsonNode.IsInteger: Boolean;
var
  Text: string;
begin
  Result := False;
  if not (FData is TJSONNumber) then
    Exit;
  Text := TJSONNumber(FData).Value;
  Result := (Pos('.', Text) = 0) and (Pos('e', Text) = 0) and (Pos('E', Text) = 0);
end;

function TExpJsonNode.Count: Integer;
begin
  if FData is TJSONArray then
    Result := TJSONArray(FData).Count
  else if FData is TJSONObject then
    Result := TJSONObject(FData).Count
  else
    Result := 0;
end;

function TExpJsonNode.Item(AIndex: Integer): IExpJson;
begin
  if FData is TJSONObject then
    Result := TExpJsonNode.Create(FDocument, TJSONObject(FData).Pairs[AIndex].JsonValue)
  else
    Result := TExpJsonNode.Create(FDocument, TJSONArray(FData).Items[AIndex]);
end;

function TExpJsonNode.Key(AIndex: Integer): string;
begin
  Result := TJSONObject(FData).Pairs[AIndex].JsonString.Value;
end;

function TExpJsonNode.Get(const AName: string): IExpJson;
var
  Member: TJSONValue;
begin
  Result := nil;
  if not (FData is TJSONObject) then
    Exit;
  Member := TJSONObject(FData).GetValue(AName);
  if Member <> nil then
    Result := TExpJsonNode.Create(FDocument, Member);
end;

function TExpJsonNode.AsString: string;
begin
  Result := TJSONString(FData).Value;
end;

function TExpJsonNode.AsInt64: Int64;
begin
  Result := TJSONNumber(FData).AsInt64;
end;

function TExpJsonNode.AsFloat: Double;
begin
  Result := TJSONNumber(FData).AsDouble;
end;

function TExpJsonNode.AsBoolean: Boolean;
begin
  Result := TJSONBool(FData).AsBoolean;
end;

function TExpJsonNode.ToJson: string;
begin
  Result := FData.ToJSON;
end;

function ParseDocument(const AText: string): TExpJsonData;
begin
  Result := TJSONObject.ParseJSONValue(AText, True);
end;

{$ENDIF}

function ExpJsonParse(const AText: string): IExpJson;
var
  Data: TExpJsonData;
  Document: IInterface;
begin
  try
    Data := ParseDocument(AText);
  except
    on E: Exception do
      raise EExpDecodeError.Create('the answer is not JSON: ' + E.Message);
  end;
  if Data = nil then
    raise EExpDecodeError.Create('the answer is not JSON');
  Document := TExpJsonDocument.Create(Data);
  Result := TExpJsonNode.Create(Document, Data);
end;

function ExpPresent(const AValue: IExpJson): Boolean;
begin
  Result := (AValue <> nil) and not AValue.IsNull;
end;

function ExpFieldValue(const AFields: IExpJson; const AName: string): IExpJson;
begin
  Result := nil;
  if AFields <> nil then
    Result := AFields.Get(AName);
  if not ExpPresent(Result) then
    Result := nil;
end;

procedure Mismatch(const AWhere, AWant: string);
begin
  raise EExpDecodeError.CreateFmt('%s: not %s', [AWhere, AWant]);
end;

procedure ExpExpectObject(const AValue: IExpJson; const AWhere: string);
begin
  if (AValue = nil) or (AValue.Kind <> jkObject) then
    Mismatch(AWhere, 'an object');
end;

procedure ExpExpectArray(const AValue: IExpJson; const AWhere: string);
begin
  if (AValue = nil) or (AValue.Kind <> jkArray) then
    Mismatch(AWhere, 'an array');
end;

procedure ExpMissing(const AWhere, AName: string);
begin
  raise EExpDecodeError.CreateFmt('%s: %s is missing or null', [AWhere, AName]);
end;

function ExpAsString(const AValue: IExpJson; const AWhere: string): string;
begin
  if AValue.Kind <> jkString then
    Mismatch(AWhere, 'a string');
  Result := AValue.AsString;
end;

function ExpAsInt64(const AValue: IExpJson; const AWhere: string): Int64;
begin
  if (AValue.Kind <> jkNumber) or not AValue.IsInteger then
    Mismatch(AWhere, 'an integer');
  Result := AValue.AsInt64;
end;

function ExpAsFloat(const AValue: IExpJson; const AWhere: string): Double;
begin
  if AValue.Kind <> jkNumber then
    Mismatch(AWhere, 'a number');
  Result := AValue.AsFloat;
end;

function ExpAsBoolean(const AValue: IExpJson; const AWhere: string): Boolean;
begin
  if AValue.Kind <> jkBoolean then
    Mismatch(AWhere, 'a boolean');
  Result := AValue.AsBoolean;
end;

function ExpJsonString(const AValue: string): string;
var
  I: Integer;
  C: Char;
begin
  Result := '"';
  for I := 1 to Length(AValue) do
  begin
    C := AValue[I];
    case C of
      '"': Result := Result + '\"';
      '\': Result := Result + '\\';
      #8: Result := Result + '\b';
      #9: Result := Result + '\t';
      #10: Result := Result + '\n';
      #12: Result := Result + '\f';
      #13: Result := Result + '\r';
    else
      if Ord(C) < 32 then
        Result := Result + '\u' + IntToHex(Ord(C), 4)
      else
        Result := Result + C;
    end;
  end;
  Result := Result + '"';
end;

function ExpJsonFloat(AValue: Double): string;
var
  Settings: TFormatSettings;
begin
{$IFDEF FPC}
  Settings := DefaultFormatSettings;
{$ELSE}
  Settings := TFormatSettings.Invariant;
{$ENDIF}
  Settings.DecimalSeparator := '.';
  Result := FloatToStr(AValue, Settings);
end;

function ExpJsonStrings(const AValues: array of string): string;
var
  I: Integer;
begin
  Result := '[';
  for I := Low(AValues) to High(AValues) do
  begin
    if I > Low(AValues) then
      Result := Result + ',';
    Result := Result + ExpJsonString(AValues[I]);
  end;
  Result := Result + ']';
end;

function ExpJsonInt64s(const AValues: array of Int64): string;
var
  I: Integer;
begin
  Result := '[';
  for I := Low(AValues) to High(AValues) do
  begin
    if I > Low(AValues) then
      Result := Result + ',';
    Result := Result + IntToStr(AValues[I]);
  end;
  Result := Result + ']';
end;

procedure ExpJsonMember(var AMembers: string; const AName, AJson: string);
begin
  if AMembers <> '' then
    AMembers := AMembers + ',';
  AMembers := AMembers + ExpJsonString(AName) + ':' + AJson;
end;

function ExpJoinStrings(const AValues: array of string): string;
var
  I: Integer;
begin
  Result := '';
  for I := Low(AValues) to High(AValues) do
  begin
    if I > Low(AValues) then
      Result := Result + ',';
    Result := Result + AValues[I];
  end;
end;

function ExpJoinInt64s(const AValues: array of Int64): string;
var
  I: Integer;
begin
  Result := '';
  for I := Low(AValues) to High(AValues) do
  begin
    if I > Low(AValues) then
      Result := Result + ',';
    Result := Result + IntToStr(AValues[I]);
  end;
end;

function ExpBoolText(AValue: Boolean): string;
begin
  if AValue then
    Result := 'true'
  else
    Result := 'false';
end;

end.
