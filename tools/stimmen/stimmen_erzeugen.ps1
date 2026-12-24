# Platzhalterstimmen der Missionen als MP3 (LIESMICH.md). Windows PowerShell 5.1.
#   powershell -ExecutionPolicy Bypass -File tools\stimmen\stimmen_erzeugen.ps1 -Godot <Godot-Exe>
param([Parameter(Mandatory = $true)][string]$Godot)
$ErrorActionPreference = 'Stop'
$projekt = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$ziel = Join-Path $projekt 'assets\audio\voice'
$liste = Join-Path ([IO.Path]::GetTempPath()) ('zeilen_' + [Guid]::NewGuid().ToString('N') + '.json')
$p = Start-Process -FilePath $Godot -Wait -PassThru -WindowStyle Hidden -ArgumentList @(
    '--headless', '--path', "`"$projekt`"", '-s', 'res://tools/stimmen/zeilen.gd', '--', "`"$liste`"")
if (-not (Test-Path $liste)) { throw "Godot hat keine Zeilenliste geschrieben (Exit $($p.ExitCode))." }
$zeilen = Get-Content $liste -Raw -Encoding UTF8 | ConvertFrom-Json
Remove-Item $liste

Add-Type -AssemblyName System.Runtime.WindowsRuntime
[void][Windows.Media.SpeechSynthesis.SpeechSynthesizer, Windows.Media.SpeechSynthesis, ContentType = WindowsRuntime]
[void][Windows.Media.Transcoding.MediaTranscoder, Windows.Media.Transcoding, ContentType = WindowsRuntime]
[void][Windows.Media.MediaProperties.MediaEncodingProfile, Windows.Media.MediaProperties, ContentType = WindowsRuntime]
[void][Windows.Storage.Streams.InMemoryRandomAccessStream, Windows.Storage.Streams, ContentType = WindowsRuntime]
$methoden = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 }
$mitErgebnis = $methoden | Where-Object { $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
$mitFortschritt = $methoden | Where-Object { $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncActionWithProgress`1' } | Select-Object -First 1
function Warte($op, [Type]$typ) {
    $t = $mitErgebnis.MakeGenericMethod($typ).Invoke($null, @($op)); $t.Wait(); $t.Result
}

# Was zuletzt gesprochen wurde: nur neue und geaenderte Zeilen entstehen neu.
$standDatei = Join-Path $PSScriptRoot 'stand.json'
$stand = @{}
if (Test-Path $standDatei) {
    (Get-Content $standDatei -Raw -Encoding UTF8 | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $stand[$_.Name] = $_.Value }
}
$stimmen = [Windows.Media.SpeechSynthesis.SpeechSynthesizer]::AllVoices | Where-Object { $_.Language -eq 'de-DE' }
$synth = New-Object Windows.Media.SpeechSynthesis.SpeechSynthesizer
$neu = 0; $aufnahmen = 0
$neuerStand = [ordered]@{}
foreach ($z in $zeilen) {
    $ordner = Join-Path $ziel $z.mission
    $datei = Join-Path $ordner ($z.line + '.mp3')
    $schluessel = $z.mission + '/' + $z.line
    if ((Test-Path (Join-Path $ordner ($z.line + '.ogg'))) -or (Test-Path (Join-Path $ordner ($z.line + '.wav')))) {
        $aufnahmen++; continue   # eine echte Aufnahme geht vor
    }
    $inhalt = '{0}|{1}|{2}' -f $z.voice, ([double]$z.pitch).ToString([Globalization.CultureInfo]::InvariantCulture), $z.text
    $neuerStand[$schluessel] = $inhalt
    if ((Test-Path $datei) -and $stand[$schluessel] -eq $inhalt) { continue }
    $stimme = $stimmen | Where-Object { $_.DisplayName -match $z.voice } | Select-Object -First 1
    if ($null -eq $stimme) { throw "Deutsche Windows-Stimme '$($z.voice)' fehlt." }
    $synth.Voice = $stimme
    $synth.Options.AudioPitch = [double]$z.pitch
    $synth.Options.SpeakingRate = 1.05
    $strom = Warte ($synth.SynthesizeTextToStreamAsync($z.text)) ([Windows.Media.SpeechSynthesis.SpeechSynthesisStream])
    $profil = [Windows.Media.MediaProperties.MediaEncodingProfile]::CreateMp3([Windows.Media.MediaProperties.AudioEncodingQuality]::Low)
    $profil.Audio = [Windows.Media.MediaProperties.AudioEncodingProperties]::CreateMp3(24000, 1, 48000)
    $aus = New-Object Windows.Storage.Streams.InMemoryRandomAccessStream
    $wandler = New-Object Windows.Media.Transcoding.MediaTranscoder
    $plan = Warte ($wandler.PrepareStreamTranscodeAsync($strom, $aus, $profil)) ([Windows.Media.Transcoding.PrepareTranscodeResult])
    if (-not $plan.CanTranscode) { throw "MP3 nicht moeglich: $($plan.FailureReason)" }
    $t = $mitFortschritt.MakeGenericMethod([double]).Invoke($null, @($plan.TranscodeAsync())); $t.Wait()
    [void](New-Item -ItemType Directory -Force $ordner)
    $lesen = [System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($aus.GetInputStreamAt(0))
    $schreiben = [IO.File]::Create($datei)
    $lesen.CopyTo($schreiben); $schreiben.Close(); $lesen.Close()
    $strom.Dispose(); $aus.Dispose()
    $neu++
}
[IO.File]::WriteAllText($standDatei, ($neuerStand | ConvertTo-Json), (New-Object Text.UTF8Encoding $false))
"$($zeilen.Count) Zeilen: $neu neu gesprochen, $aufnahmen echte Aufnahmen."
