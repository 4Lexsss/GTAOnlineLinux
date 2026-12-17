# GTAOnlineLinux

A script that lets you play GTA Online on Linux.

## Table of contents

- [Overview](#overview)
- [Installation](#installation)
- [License](#license)

## Overview

GTAOnlineLinux is a Python script for playing GTA Online on Linux. It comes in two versions, Enhanced and Legacy.

Requirements:

- bash, python and linux
- GTA installed through Steam

This might not work on immutable distros.

## Installation

Each version can be installed by running its command, or you can download the script manually.

### Enhanced

```
python3 -c "$(curl -sS https://raw.githubusercontent.com/WerIstLuka/GTAOnlineLinux/refs/heads/main/Enhanced.py)"
```

### Legacy

```
python3 -c "$(curl -sS https://raw.githubusercontent.com/WerIstLuka/GTAOnlineLinux/refs/heads/main/Legacy.py)"
```

### Manual installation

You can follow [these instructions](./manual.md).

### Windows helper scripts

- **`startup.meta`**: GTA Online groups players by the ID inside `startup.meta`.
A Linux player has to use this file to avoid BattlEye kicks, so a Windows player needs the byte-identical file to be placed in the same session pool.

### Apply

#### Legacy

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create((irm https://raw.githubusercontent.com/WerIstLuka/GTAOnlineLinux/refs/heads/main/windows/apply.ps1))) -Edition Legacy"
```

#### Enhanced

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create((irm https://raw.githubusercontent.com/WerIstLuka/GTAOnlineLinux/refs/heads/main/windows/apply.ps1))) -Edition Enhanced"
```

### Revert

#### Legacy

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create((irm https://raw.githubusercontent.com/WerIstLuka/GTAOnlineLinux/refs/heads/main/windows/revert.ps1))) -Edition Legacy"
```

#### Enhanced

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -Command "& ([scriptblock]::Create((irm https://raw.githubusercontent.com/WerIstLuka/GTAOnlineLinux/refs/heads/main/windows/revert.ps1))) -Edition Enhanced"
```

## License

This project is licensed under GPL-3.0. See [LICENSE](LICENSE).
