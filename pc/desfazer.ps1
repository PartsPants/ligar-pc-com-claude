# Desfaz a configuracao do PC. Rode no Terminal (Administrador).
# Undoes the PC setup. Run in Windows Terminal (Administrator).
& {
  $ErrorActionPreference = 'Stop'; $d = "$env:ProgramData\ssh"
  if (Get-Service sshd -ErrorAction SilentlyContinue) { Stop-Service sshd; Set-Service sshd -StartupType Disabled }
  if (Test-Path "$d\sshd_config.antes") { Move-Item "$d\sshd_config.antes" "$d\sshd_config" -Force }
  if (Test-Path "$d\administrators_authorized_keys.antes") { Move-Item "$d\administrators_authorized_keys.antes" "$d\administrators_authorized_keys" -Force }
  elseif (Test-Path "$d\administrators_authorized_keys") { Set-Content "$d\administrators_authorized_keys" '' }
  Get-NetFirewallRule -Name 'EnergiaPC' -ErrorAction SilentlyContinue | Remove-NetFirewallRule
  Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' HiberbootEnabled 1
  Write-Host 'PRONTO. SSH desativado e Inicializacao Rapida ligada. O Wake-on-LAN da placa de rede continua ativo. / DONE. SSH disabled, Fast Startup back on. Wake-on-LAN on the network card stays enabled.' -ForegroundColor Green
}
