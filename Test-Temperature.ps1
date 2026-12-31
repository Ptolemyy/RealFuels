[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$KspDir)
$ErrorActionPreference = 'Stop'

# Use Windows PowerShell on .NET Framework to inspect the game's managed types.
$managed = Join-Path $KspDir 'KSP_x64_Data\Managed'
foreach ($name in @('UnityEngine.CoreModule', 'UnityEngine', 'Assembly-CSharp-firstpass', 'Assembly-CSharp')) {
    [void][Reflection.Assembly]::LoadFrom((Join-Path $managed "$name.dll"))
}
$solver = [Reflection.Assembly]::LoadFrom((Join-Path $KspDir 'GameData\SolverEngines\Plugins\SolverEngines.dll'))
$engine = $solver.GetType('SolverEngines.ModuleEnginesSolver', $true)
$flags = [Reflection.BindingFlags]'Instance,Public,NonPublic,FlattenHierarchy'
$fields = @($engine.GetFields($flags) | Where-Object { $_.IsDefined([KSPField], $true) } | ForEach-Object { $_.Name })
if ('engineTemp' -notin $fields -and 'engineTempString' -notin $fields) {
    throw 'SolverEngines exposes neither known temperature field.'
}
Write-Host ("SolverEngines {0} exposes {1}" -f $solver.GetName().Version, (($fields | Where-Object { $_ -like 'engineTemp*' }) -join ', '))

# Compile the patch directly from the branch, exercising the four supported layouts.
$source = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Source\Engines\ModuleEnginesRF.cs'))
$patch = [regex]::Match($source, '(?s)var temperature = Fields\[.+?temperature\.group = group;').Value
if (!$patch) { throw 'Could not isolate temperature grouping code.' }
Add-Type -TypeDefinition @"
public class TemperatureTest
{
    class Field { public object group; }
    class List
    {
        public Field engineTemp, engineTempString;
        public Field this[string key]
        {
            get
            {
                if (key == "engineTemp") return engineTemp;
                if (key == "engineTempString") return engineTempString;
                throw new System.Exception("Bad field name");
            }
        }
    }

    public static void Check()
    {
        for (int i = 0; i < 4; i++)
        {
            var Fields = new List();
            if ((i & 1) != 0) Fields.engineTemp = new Field();
            if ((i & 2) != 0) Fields.engineTempString = new Field();
            object group = new object();
            $patch
            if (Fields.engineTemp != null && Fields.engineTemp.group != group)
                throw new System.Exception("Modern field not grouped");
            if (Fields.engineTempString != null &&
                    Fields.engineTempString.group != (Fields.engineTemp == null ? group : null))
                throw new System.Exception("Wrong legacy field assignment");
        }
    }
}
"@
[TemperatureTest]::Check()
Write-Host 'PASS: modern, legacy, both and no temperature field.'
