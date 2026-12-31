---
title: Accounts
description: Add your own SteamGridDB or RetroAchievements key from a phone, without typing it on the handheld.
order: 9
---

You need no account to use Uchii. Two services can add more if you have a key for them, and you paste it in from a phone, so there is no long key to type with a controller.

## The two services

| Service | What it adds | What you need |
|---|---|---|
| **SteamGridDB** | Covers, banners and logos | An **API key**: [get one](https://www.steamgriddb.com/profile/preferences/api) |
| **RetroAchievements** | Your points and progress | Your **User name** and **Web API key**: [find them](https://retroachievements.org/settings) |

Your own [RomM server](/docs/romm/#connect-uchii) connects on the same screen. It needs no key: you approve Uchii on the server.

## Add a key

1. On Uchii, open **Settings > Games and accounts** and choose the service. It shows a code.
2. Scan the code with your phone. The phone must be on the same Wi-Fi. Any computer on that Wi-Fi works too.
3. On the page that opens, fill in your key under the service, and choose **Send to Uchii**.
4. Look back at Uchii. Next to the service it says how it went.

| It says | What it means |
|---|---|
| **Checking** | Uchii is asking the service |
| **Connected** | The key works |
| **Key not accepted** | The service said no. Check the key and send it again |
| **Could not be reached** | Uchii could not get through. Check the Wi-Fi, then **Check again** |

If a service stops accepting your key later, Uchii says so once, and **Activity** keeps it under **Needs you** until it is fixed.

If Uchii is not on Wi-Fi, it says **Connect to Wi-Fi first, then open this screen again.**

The page only works while the Accounts screen shows, and its address changes every time you open it. If your phone says **Nothing here**, scan the code on Uchii's screen again.

## Change or remove a key

On the Accounts screen, move to a service that has a key:

- **A** to **Check again**
- **X** to **Remove key**

To change a key, send a new one from your phone.

## What the keys do

- **SteamGridDB**: Uchii fetches the best-liked SteamGridDB cover for each game, where there is one. Switch back to Uchii's own covers in **Settings > Home screen > Covers for store games**. On any game or system, **X** > **Change artwork** lets you pick another cover, banner or logo, and search by another name with **Y**.
- **RetroAchievements** fills the RetroAchievements widget with your points and recent games. Uchii asks for new numbers about every half hour. It also shows the achievements of your ROMs in **Settings > Emulated games > Your games**, and tells you after an emulated game what you unlocked. To unlock achievements, [sign in to the emulator](/docs/emulated-play/#achievements) too.

## Where your keys are kept

Keys stay on your device, in a file called `accounts.cfg`:

- Linux: `~/.local/share/uchii`, readable only by you
- Windows: `%APPDATA%\uchii`

Each key goes only to the service it is for, and never into Uchii's logs. More in [Privacy](/docs/privacy/).
