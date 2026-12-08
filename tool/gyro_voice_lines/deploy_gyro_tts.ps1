# Deploy Supabase Edge Function "gyro-tts" (suara Gyro langsung dari ElevenLabs).
#
# 1. Sekali saja, login ke Supabase CLI:   npx supabase login
# 2. Jalankan skrip ini dari folder proyek:
#      powershell -ExecutionPolicy Bypass -File tool/gyro_voice_lines/deploy_gyro_tts.ps1
#
# Kunci ElevenLabs dibaca dari tool/gyro_voice_lines/elevenlabs_key.txt lalu
# disimpan sebagai secret ELEVENLABS_API_KEY di Supabase. Nilainya tidak
# pernah ditampilkan; file sementara langsung dihapus.
$ErrorActionPreference = 'Stop'
$ref = 'ctdglzvbmhmgrsykikni'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$keyFile = Join-Path $PSScriptRoot 'elevenlabs_key.txt'
if (-not (Test-Path $keyFile)) { throw "Kunci tidak ada: $keyFile" }
$key = (Get-Content $keyFile -Raw).Trim()
if (-not $key.StartsWith('sk_')) { throw 'Isi elevenlabs_key.txt bukan kunci API (harus diawali sk_).' }

$envFile = Join-Path $env:TEMP ('gyro_tts_' + [guid]::NewGuid().ToString('N') + '.env')
Set-Content -Path $envFile -Value "ELEVENLABS_API_KEY=$key" -Encoding ascii
try {
    Write-Host "Menyimpan secret ELEVENLABS_API_KEY (...$($key.Substring($key.Length - 4)))"
    npx --yes supabase secrets set --project-ref $ref --env-file $envFile
    if ($LASTEXITCODE -ne 0) { throw 'Gagal menyimpan secret (sudah npx supabase login?).' }
} finally {
    Remove-Item $envFile -Force -ErrorAction SilentlyContinue
}

Push-Location $root
try {
    Write-Host 'Deploy fungsi gyro-tts...'
    npx --yes supabase functions deploy gyro-tts --project-ref $ref --use-api
    if ($LASTEXITCODE -ne 0) { throw 'Deploy gagal.' }
} finally {
    Pop-Location
}
Write-Host 'Selesai. Gyro sekarang bisa mengucapkan kalimat berisi data.'
