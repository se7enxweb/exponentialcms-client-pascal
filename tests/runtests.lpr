// SPDX-License-Identifier: MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later
// SPDX-FileCopyrightText: 2026 7x (se7enx.com)

// Runs the FPCUnit tests of tests/exptests.pas; exits with 1 when one fails. The client tests run against the mock
// of the API (tests/mock_server.py) at EXP_MOCK_URL, and are skipped without it.
program runtests;

{$IFDEF FPC}{$mode delphi}{$H+}{$ENDIF}

uses
  SysUtils, fpcunit, testregistry, exptests;

var
  R: TTestResult;
  I: Integer;
begin
  R := TTestResult.Create;
  try
    GetTestRegistry.Run(R);
    for I := 0 to R.Failures.Count - 1 do
      WriteLn('FAIL ', TTestFailure(R.Failures[I]).AsString);
    for I := 0 to R.Errors.Count - 1 do
      WriteLn('ERROR ', TTestFailure(R.Errors[I]).AsString);
    WriteLn(R.RunTests, ' tests, ', R.NumberOfFailures, ' failures, ', R.NumberOfErrors, ' errors');
    if (R.NumberOfFailures > 0) or (R.NumberOfErrors > 0) then
      ExitCode := 1;
  finally
    R.Free;
  end;
end.
