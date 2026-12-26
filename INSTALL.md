# Installing Hold the Line

The program is called **Jacobs War Front**, as it always was: that's where your saved game lives.

There's a download for **Mac**, **Windows PC** and **Linux**, all on the
[Releases page](https://github.com/marknakasone85/Hold-the-Line/releases) under **Assets**. Nothing else
needs installing. Macs, PCs and Linux computers can play together on the same Wi-Fi.

## On a Mac (Apple chip or Intel)

1. Open the [Releases page](https://github.com/marknakasone85/Hold-the-Line/releases) and, under **Assets**,
   download **WarFront-mac.zip**. Nothing else needs installing.
2. Double-click the zip to unzip it, then drag **Jacobs War Front** into your **Applications** folder.
3. The first time you open it, macOS blocks it, because it isn't from the App Store:
   - Press **Done**, open **System Settings > Privacy & Security**, scroll down and press **Open Anyway**.
   - On older macOS you can instead right-click the app and choose **Open**.

## On a Windows PC (64-bit Windows 10 or 11)

1. Download **WarFront-windows.zip**, right-click it and choose **Extract All** (don't run the game from inside
   the zip).
2. Open the **Jacobs War Front** folder and double-click **JacobsWarFront.exe**.
3. The first time, Windows says **"Windows protected your PC"**, because the game isn't from a big company.
   Press **More info**, then **Run anyway**.
4. When Windows Firewall asks, tick **Private networks** and press **Allow**. That's what lets friends on your
   Wi-Fi find your game.

It needs a graphics card from about the last eight years (Vulkan or DirectX 12); updating the graphics driver
helps if it won't start. On a slower laptop, lower the quality in **SETTINGS**.

## On Linux (64-bit)

1. Download **WarFront-linux.zip** and unzip it.
2. Run **JacobsWarFront.x86_64** in the **Jacobs War Front** folder (double-click it, or `./JacobsWarFront.x86_64`
   in a terminal). If it won't start, make it runnable with `chmod +x JacobsWarFront.x86_64`.
3. It needs Vulkan graphics drivers (most Linux systems have them). If your firewall is on, let the game in:
   `sudo ufw allow 24680:24681/udp`.
4. The radio speaks English with the computer's own voices through speech-dispatcher
   (`sudo apt install speech-dispatcher`); without it the radio uses its crackly made-up voices.

## The source code

The green **Code > Download ZIP** button gives you the source code instead, which needs
[Godot 4.7](https://godotengine.org) to run.

## Playing together on the same Wi-Fi

- Every computer needs the **same version** (it's on the start screen). When a new version comes out, update every computer.
- Everybody opens the game and presses **PLAY TOGETHER**. One of you hosts; on the other computers the button turns into **JOIN BEN'S GAME!**
  (or whatever the host is called). No code, no account, no internet.
- **The computer asks for permission once.** On a Mac: **Allow** for incoming connections and for finding devices on your local network. On a PC: tick
  **Private networks**, then **Allow**.
- **It isn't showing up?** Check that everybody is on the same Wi-Fi (not a guest network). On a Mac look in **System Settings > Privacy & Security >
  Local Network**: it should be switched on for Jacobs War Front. If the host said **Don't Allow** to incoming connections, change it in **System
  Settings > Network > Firewall > Options**. On a PC the Wi-Fi has to be a **Private network** (Settings > Network & internet > Wi-Fi > your
  network): Windows hides games on a **Public** one.
- The host picks the level, battle or monster, and starts the next one. The others can come late, leave, and come back.

## Updating

Download the new zip and unzip it. On a Mac, drag the app into **Applications** again, replacing the old copy;
on a PC or Linux, replace the old folder. Your coins, upgrades and campaign progress are kept: they're saved
separately from the game.
