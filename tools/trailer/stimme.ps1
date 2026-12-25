# Trailer: Platzhalterstimme der Werwoelfin (Windows-Stimme Katja wie in den Missionen, tools\stimmen). Windows PowerShell 5.1.
#   powershell -ExecutionPolicy Bypass -File stimme.ps1 <ordner>      -> <ordner>\satz_1.wav ...
param([Parameter(Mandatory = $true)][string]$Ordner)
$ErrorActionPreference = 'Stop'
$saetze = Get-Content (Join-Path $PSScriptRoot 'rede.txt') -Encoding UTF8 | Where-Object { $_.Trim() -and -not $_.StartsWith('#') }
Add-Type -AssemblyName System.Runtime.WindowsRuntime
[void][Windows.Media.SpeechSynthesis.SpeechSynthesizer, Windows.Media.SpeechSynthesis, ContentType = WindowsRuntime]
$warten = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
$synth = New-Object Windows.Media.SpeechSynthesis.SpeechSynthesizer
$synth.Voice = [Windows.Media.SpeechSynthesis.SpeechSynthesizer]::AllVoices | Where-Object { $_.DisplayName -match 'Katja' } | Select-Object -First 1
if ($null -eq $synth.Voice) { throw "Windows-Stimme Katja fehlt." }
$synth.Options.AudioPitch = 0.80
$synth.Options.SpeakingRate = 0.92
$n = 0
foreach ($satz in $saetze) {
    $n++
    $t = $warten.MakeGenericMethod([Windows.Media.SpeechSynthesis.SpeechSynthesisStream]).Invoke($null, @($synth.SynthesizeTextToStreamAsync($satz.Trim())))
    $t.Wait()
    $lesen = [System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($t.Result.GetInputStreamAt(0))
    $schreiben = [IO.File]::Create((Join-Path $Ordner "satz_$n.wav"))
    $lesen.CopyTo($schreiben); $schreiben.Close(); $lesen.Close()
}
"$n Saetze"
