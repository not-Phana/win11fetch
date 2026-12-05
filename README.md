# win11fetch

A lightweight, real-time Windows 11 `fastfetch`-style system monitor and welcome banner for PowerShell and Command Prompt.

## Features

- **Fluent Windows 11 Logo**: Classic 4-pane ASCII logo in a 4-tone Windows 11 cyan/blue palette.
- **Real-Time Live Mode**: Ticks live in-place using the terminal alternate screen buffer (zero scrollback spam), updating:
  - Local date & clock (to the second)
  - System uptime (days, hours, mins, secs)
  - Background-polled CPU load % + progress bar
  - Instant RAM usage & progress bar
  - All fixed local drives (`C:\`, `E:\`, etc.)
- **Zero External Dependencies**: Pure PowerShell + built-in Windows/CIM/.NET APIs. Works in **PowerShell 7+**, **Windows PowerShell 5.1**, and **Command Prompt (`cmd.exe`)**.
- **Snapshot Mode**: Pass `-Once` for a single static `fastfetch`-style readout.

## Installation

### Option 1: From a cloned repository

```powershell
git clone https://github.com/not-Phana/win11fetch-.git
cd win11fetch-
.\install.ps1
```

### Option 2: One-line PowerShell install

```powershell
irm https://raw.githubusercontent.com/not-Phana/win11fetch-/main/install.ps1 | iex
```

By default, `install.ps1` installs `win11fetch.ps1` and `win11fetch.cmd` into `%USERPROFILE%\.local\bin` and adds it to your User `PATH`.

## Usage

```powershell
# Live real-time monitor (press Q, Esc, Enter, or Ctrl+C to exit)
win11fetch

# Single static snapshot
win11fetch -Once

# Show version or help
win11fetch -Version
win11fetch -Help
```

## Uninstall

```powershell
.\uninstall.ps1
```

## GitHub Repository Metadata

**Description (Short):**
> Real-time Windows 11 fastfetch-style system monitor CLI for PowerShell and Command Prompt.

**Topics:**
`windows-11` `powershell` `fastfetch` `system-monitor` `cli` `terminal` `windows-terminal` `ascii-art`

## License

MIT
