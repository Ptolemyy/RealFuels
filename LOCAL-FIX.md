# RealFuels 12.9.1 and SolverEngines temperature labels

This patch starts at upstream tag `rf-v12.9.1` (fbeaae8). It keeps the RealFuels assembly version 12.9.1.0. The Windows local build uses file version 12.9.1.1 and informational version 12.9.1+temperature-fix.

The original `ModuleEnginesRF.Start()` uses the name `engineTempString` to look up a field for the part action window. A new SolverEngines assembly can instead publish `engineTemp`. The KSP field indexer returns null for a missing field, so the old group assignment could terminate Start before setting the other groups, calling SetFields or marking the engine started.

The patch looks up the current name, falls back to the legacy name and skips only this optional display group assignment if neither exists. It changes no propellant, thrust, ignition, throttle or ullage parameters.

## Build and test on Windows

With Visual Studio C# build tools, KSP 1.12.5 and SolverEngines already installed, run the following in Windows PowerShell from the checkout.

```powershell
.\Build-LocalFix.ps1 -KspDir 'D:\KSP'
.\Test-Temperature.ps1 -KspDir 'D:\KSP'
```

The build script invokes Roslyn with the local libraries and source list in RealFuels.csproj. It writes only to the build output directory. Set `-Compiler` if csc.exe cannot be located by vswhere. The test inspects the installed SolverEngines field metadata, then compiles the grouping fragment and checks all four field combinations.

For installation, close KSP and back up the original DLL and PDB outside GameData. Copy only the matching RealFuels.dll and RealFuels.pdb from `Source\bin\LocalFix` to `GameData\RealFuels\Plugins`. Keep your other files. Load an engine in flight, open its action window, and check KSP.log for errors in ModuleEnginesRF.Start.

The tests verify field selection and the managed dependency metadata. An in-game flight check is a separate integration test.
