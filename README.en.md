# Turn your PC on and off by asking Claude, with an old Android phone

[Português](README.md) | **English**

Tell Claude **"turn on my PC"** or **"turn off my PC"** from anywhere. An Android phone sitting at home is the bridge: it wakes the PC with Wake-on-LAN and shuts it down over SSH. No open ports on your router, and no custom program on the PC.

## How it works

```
You → Claude → queue in Supabase ← phone at home (checks every 10 s)
                                      ├─ on:  Wake-on-LAN packet → the PC's network card
                                      └─ off: SSH, with a key that does only that → Windows
```

A powered-off PC receives nothing from the internet, so some always-on device has to be on the same network. The phone only makes outgoing connections, so it works behind CGNAT too.

## What you need

- A Windows 10 or 11 PC on a **network cable**, with a motherboard that supports Wake-on-LAN
- An Android 7 or newer phone, in good shape, on the same network's Wi-Fi
- A free [Supabase](https://supabase.com) account
- Claude with the Supabase connector

## Setup

### 1. Supabase
Create a project and run [`supabase/esquema.sql`](supabase/esquema.sql) in the SQL Editor.

### 2. Phone
1. From [F-Droid](https://f-droid.org), install **Termux**, **Termux:Boot** and **Termux:API**. All three must come from the same source. Open Termux:Boot and Termux:API once.
2. Exempt all three from battery optimization.
3. In Termux, run `termux-setup-storage`, accept the permission, then run:

```
pkg install -y git
git clone https://github.com/PartsPants/ligar-pc-com-claude
bash ligar-pc-com-claude/celular/instalar.sh en
```

It asks for the Supabase URL and **publishable** key, your Windows user name and the PC's MAC address (run `getmac /v` on Windows and use the wired card's). Keys are created on the phone itself. Two files with no secrets land in `Downloads/energia-pc` for the next steps.

### 3. Register the phone
Run the generated `1-registrar.sql` in the Supabase SQL Editor.

### 4. PC
1. Install OpenSSH Server in **Settings > System > Optional features**. If Windows cannot find the files, use Microsoft's `.msi` from [Win32-OpenSSH](https://github.com/PowerShell/Win32-OpenSSH/releases) and check that the publisher is Microsoft Corporation.
2. Read the generated `2-configurar-pc.ps1`, copy its contents, paste them into **Terminal (Administrator)** and press Enter. It should end with `DONE`.
3. In the BIOS, enable Wake-on-LAN (look for "PME", "Wake" or "Power On By PCI-E") and disable "ErP". To enter the BIOS from Windows: `shutdown /r /fw /t 0`.

To undo it, use [`pc/desfazer.ps1`](pc/desfazer.ps1).

### 5. Claude
Replace `YOUR_PROJECT` in [`skill/pc-power/SKILL.md`](skill/pc-power/SKILL.md) with your project code and add the skill to Claude.

## Test before you rely on it

Do these at home. They are how we found the problems below.

- [ ] Ask to turn off, then cancel during the countdown
- [ ] Turn off, then back on
- [ ] Restart the phone **without unlocking the screen**
- [ ] Cut power to the PC, modem, router and charger, then restore it all at once
- [ ] Leave the phone alone for hours with the screen off

## Problems we ran into

| Problem | Fix |
|---|---|
| The phone restarts and asks for a password before loading (older Samsung) | Turn off **Secure startup** in Biometrics and security |
| The PC does not wake after a power outage | In the BIOS, set **Restore AC Power Loss** to **Power On**: it starts by itself when power returns |
| The phone does not rejoin Wi-Fi with the screen off | The program restarts Wi-Fi by itself, through Termux:API |
| Play Protect blocks Termux | Install with `adb`, after checking that the file is F-Droid's original |
| The PC and the phone cannot see each other | Both must be on the same router, not one on the modem and one on the router |
| Shutting down from the Start menu breaks Wake-on-LAN | The script turns Fast Startup off |

An earlier attempt ran a PowerShell program on the PC that polled the queue as a service. The antivirus flagged it as a backdoor, and fairly so: it behaves like one. That is why the PC uses only Microsoft's OpenSSH.

## Security

- **What the PC accepts:** keys only, no password. Each key runs one fixed command (`shutdown /s /t 60`, `/h` or `/a`), with no terminal, tunnel or file copy.
- **If you already use SSH on this PC:** the script replaces `sshd_config` and `administrators_authorized_keys`. The previous versions are kept with the ending `.antes`.
- **Firewall:** port 22 accepts the local network only. Do not open it on your router.
- **Secrets:** they stay in `~/energia` on the phone. Supabase stores only the secret's SHA-256 hash. Never use the `secret` or `service_role` key.
- **Who can turn off the PC:** anyone with access to your Supabase project, your Claude account or the phone. None of them gets access to your files through this system.
- **Turning off force-closes programs** after 60 seconds. Unsaved work is lost.
- **Battery:** do not leave a swollen, broken or hot phone charging unattended. Without a phone in good shape, prefer a Raspberry Pi.

## Limits

- After turning on, the PC stops at the sign-in screen. Programs open only after someone signs in.
- Free Supabase projects pause when idle. The phone's polling should prevent that.
- Tested in a single home: BIOSTAR H410MH board, Windows 11, Galaxy Note 9 on Android 10. The installer that creates keys on the phone was tested in simulation, not yet on a real device.

## Names in the code

The code uses Portuguese names. These are the ones you will meet:

| Name | Meaning |
|---|---|
| `energia` | power |
| `ligar`, `desligar`, `hibernar`, `cancelar` | turn on, turn off, hibernate, cancel |
| `ver`, `pedir`, `acompanhar` | status, request, follow |
| `celular`, `ponte` | phone, bridge |
| `instalar`, `configurar`, `desfazer`, `registrar` | install, set up, undo, register |

## Similar projects

- [Wake-on-LAN-Bot](https://github.com/Plus98ir/Wake-on-LAN-Bot) and [android-wol-gateway](https://github.com/sisig0at/android-wol-gateway): Android with Termux, through a Telegram bot
- [wolgate](https://github.com/linusaltacc/wolgate): ESP8266 and a Cloudflare Worker
- [workstation-remote-mcp](https://github.com/mpandudc/workstation-remote-mcp): MCP server with Wake-on-LAN and shutdown

What is different here: you ask Claude directly, with no bot or server of your own, and the PC shuts down without a custom agent.

## Contribute

Did it work on another device, or fail? Tell us in an [issue](https://github.com/PartsPants/ligar-pc-com-claude/issues/new/choose). See also [how to contribute](CONTRIBUTING.md) and the [code of conduct](CODE_OF_CONDUCT.md). Security problems follow the [security policy](SECURITY.md), never a public issue.

## License

[MIT](LICENSE). Built with help from Claude. Use at your own risk.
