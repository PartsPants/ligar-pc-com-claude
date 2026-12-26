# Rode no Terminal (Administrador) do Windows. Leia antes: cada parte esta comentada.
# Run in Windows Terminal (Administrator). Read it first: every part is commented.
& {
  $ErrorActionPreference = 'Stop'; $d = "$env:ProgramData\ssh"
  # 1. Usa o OpenSSH da Microsoft ja instalado / uses Microsoft's OpenSSH, already installed
  if (-not (Get-Service sshd -ErrorAction SilentlyContinue)) { throw 'Instale primeiro o Servidor OpenSSH (veja o README). Nada foi alterado. / Install OpenSSH Server first (see the README). Nothing was changed.' }
  Start-Service sshd; Set-Service sshd -StartupType Automatic
  $exe = (Get-CimInstance Win32_Service -Filter "Name='sshd'").PathName.Trim('"')
  foreach ($f in 'sshd_config', 'administrators_authorized_keys') {
    if ((Test-Path "$d\$f") -and -not (Test-Path "$d\$f.antes")) { Copy-Item "$d\$f" "$d\$f.antes" } }
  # 2. So entra com chave, e cada chave so faz uma coisa / keys only, and each key does a single thing
  [IO.File]::WriteAllLines("$d\sshd_config", [string[]]@(
    'PubkeyAuthentication yes', 'PasswordAuthentication no', 'AuthenticationMethods publickey',
    'AllowTcpForwarding no', 'AllowAgentForwarding no', 'AuthorizedKeysFile __PROGRAMDATA__/ssh/administrators_authorized_keys'))
  [IO.File]::WriteAllLines("$d\administrators_authorized_keys", [string[]]@(
    'restrict,command="C:\Windows\System32\shutdown.exe /s /t 60" ssh-ed25519 @@DESLIGAR@@ desligar',
    'restrict,command="C:\Windows\System32\shutdown.exe /h" ssh-ed25519 @@HIBERNAR@@ hibernar',
    'restrict,command="C:\Windows\System32\shutdown.exe /a" ssh-ed25519 @@CANCELAR@@ cancelar'))
  icacls "$d\administrators_authorized_keys" /inheritance:r /grant '*S-1-5-18:F' '*S-1-5-32-544:F' | Out-Null
  & $exe -t; if ($LASTEXITCODE) { throw 'Configuracao do SSH recusada / SSH configuration rejected' }
  Restart-Service sshd
  # 3. Firewall: so aparelhos da rede de casa / home network only
  Get-NetFirewallRule -DisplayName 'OpenSSH SSH Server*' -ErrorAction SilentlyContinue | Disable-NetFirewallRule
  if (-not (Get-NetFirewallRule -Name 'EnergiaPC' -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -Name 'EnergiaPC' -DisplayName 'Energia do PC' -Direction Inbound -Protocol TCP -LocalPort 22 -RemoteAddress LocalSubnet -Action Allow | Out-Null }
  # 4. Placa de rede acorda o PC; Inicializacao Rapida desligada / Wake-on-LAN on, Fast Startup off
  $p = Get-NetAdapter -Physical | Where-Object MacAddress -eq '@@MAC@@'
  if (-not $p) { throw 'Nao achei a placa de rede com esse MAC. O SSH ja foi configurado; falta o Wake-on-LAN. / No network card with that MAC. SSH is set up; Wake-on-LAN is not.' }
  foreach ($o in '*WakeOnMagicPacket', 'S5WakeOnLan') {
    if (Get-NetAdapterAdvancedProperty -Name $p.Name -AllProperties | Where-Object RegistryKeyword -eq $o) {
      Set-NetAdapterAdvancedProperty -Name $p.Name -RegistryKeyword $o -RegistryValue 1 -NoRestart } }
  powercfg /deviceenablewake $p.InterfaceDescription
  Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' HiberbootEnabled 0
  Write-Host 'PRONTO / DONE. SSH:' (Get-Service sshd).Status '| Usuario / user:' $env:USERNAME -ForegroundColor Green
}
