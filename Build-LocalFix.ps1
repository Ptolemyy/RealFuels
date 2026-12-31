[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$KspDir,
    [string]$OutDir = (Join-Path $PSScriptRoot "Source\bin\LocalFix"),
    [string]$Compiler
)

$ErrorActionPreference = 'Stop'
if (-not $Compiler) {
    $locator = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (Test-Path -LiteralPath $locator) {
        $Compiler = & $locator -latest -products '*' -requires Microsoft.Component.MSBuild -find 'MSBuild\Current\Bin\Roslyn\csc.exe' | Select-Object -First 1
    }
}
if (-not $Compiler) { throw "Supply -Compiler with the full path to Roslyn csc.exe." }

$KspDir = (Resolve-Path -LiteralPath $KspDir).Path
$managed = Join-Path $KspDir 'KSP_x64_Data\Managed'
$plugins = Join-Path $KspDir 'GameData\SolverEngines\Plugins'
$source = Join-Path $PSScriptRoot 'Source'
$OutDir = [IO.Path]::GetFullPath($OutDir)
if ($OutDir.StartsWith("$KspDir\", [StringComparison]::OrdinalIgnoreCase) -or $OutDir -eq $KspDir) {
    throw 'Choose an output directory outside the game installation.'
}
[void][IO.Directory]::CreateDirectory($OutDir)
[xml]$project = Get-Content -LiteralPath (Join-Path $source 'RealFuels.csproj') -Raw
$references = @('mscorlib.dll', 'System.Core.dll', 'Assembly-CSharp-firstpass.dll') | ForEach-Object { Join-Path $managed $_ }
foreach ($item in $project.Project.ItemGroup.Reference) {
    if (!$item.Include) { continue }
    $name = $item.Include.Split(',')[0] + '.dll'
    if ($name -eq 'SolverEngines.dll') {
        $references += Join-Path $plugins $name
    } else {
        $references += Join-Path $managed $name
    }
}
$info = [IO.File]::ReadAllText((Join-Path $source 'assembly\AssemblyInfoRF.in'))
$info = $info.Replace('@FILE_VERSION@','12.9.1').Replace('@FULL_VERSION@','12.9.1+temperature-fix')
$info = $info.Replace('@MAJOR_VERSION@','12').Replace('@MINOR_VERSION@','9').Replace('@PATCH_VERSION@','1')
$info = $info.Replace('AssemblyFileVersion("12.9.1")','AssemblyFileVersion("12.9.1.1")')
$generated = Join-Path $OutDir 'AssemblyInfoRF.cs'
[IO.File]::WriteAllText($generated, $info)
$files = foreach ($item in $project.Project.ItemGroup.Compile) {
    if ($item.Include -eq 'assembly\AssemblyInfoRF.cs') { $generated }
    elseif ($item.Include) { Join-Path $source $item.Include }
}
foreach ($path in $references + $files) {
    if (!(Test-Path -LiteralPath $path -PathType Leaf)) { throw "Missing input $path" }
}
$target = Join-Path $OutDir 'RealFuels.dll'
$flags = @('/nologo', '/deterministic+', '/optimize+', '/warn:4', '/codepage:65001')
$refs = $references | ForEach-Object { "/reference:$_" }
& $Compiler @flags /target:library /nostdlib+ /noconfig /debug:portable "/pathmap:$source=Source,$OutDir=Generated" "/out:$target" @refs @files
if ($LASTEXITCODE -ne 0) { throw "RealFuels build failed." }
Get-FileHash -LiteralPath $target -Algorithm SHA256
