# UpdateGlance

A KDE Plasma 6 widget for Arch-based Linux distributions that shows waiting repository and AUR updates, and can install the repository ones.

<img src="screenshots/UpdateGlance.png" alt="UpdateGlance screenshot" width="459">

## Features

- Update count in the panel or system tray, checked every 1, 3, 6 or 24 hours
- Updates grouped into system, apps and libraries, and AUR, with the total download size
- Progress and the full pacman log while updating
- A note when the kernel was updated and a restart is needed, or when there are new `.pacnew` files
- Optional notifications

## Requirements

- An Arch-based distribution with systemd
- `fish` and `pacman-contrib`
- `libnotify` for notifications
- `paru` or `yay` to check the AUR (optional)

```sh
sudo pacman -S --needed fish pacman-contrib libnotify
```

## What the Update button does

**It runs `pacman -Syu --noconfirm` as administrator**, after asking for your password. pacman won't stop to ask questions, so check the [Arch news](https://archlinux.org/news/) first when a big update is waiting. If you'd rather review each step, update in a terminal and use the widget only to see what's waiting.

- The update runs as a separate system service, so closing the popup or restarting Plasma doesn't interrupt it.
- AUR packages are never installed by the widget. It gives you a command to copy, so you can review them in a terminal.
- Checking for updates doesn't need administrator rights and uses its own copy of the package database.

## Install

You need KDE Plasma 6.

```sh
git clone https://github.com/NulaDev/UpdateGlance.git
cd UpdateGlance
kpackagetool6 --type Plasma/Applet --install package
```

Then right-click your panel or desktop, choose **Add or Manage Widgets…**, and search for **UpdateGlance**.

To update, run `git pull`, then the same command with `--upgrade` instead of `--install`, and log out and back in.

To remove it:

```sh
kpackagetool6 --type Plasma/Applet --remove com.nuladev.updateglance
```

## License

GPL-3.0-or-later. See [LICENSE](LICENSE).
