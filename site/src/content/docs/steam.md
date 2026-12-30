---
title: Add it to Steam
description: Start Uchii from Steam, so it runs in Game Mode and your controller works in it.
order: 2
---

Started from Steam, Uchii runs in Game Mode and your controller works in it. It shows up in your library as a Non-Steam game.

## On SteamOS and Bazzite

The installer does this for you, as long as Steam is open in Desktop Mode while it runs. Look for Uchii in your library, under **Non-Steam**.

If Steam was closed at the time, open it and paste the install lines from [Install](/docs/install/#linux-handhelds) again. Running them twice is safe, and your settings stay.

## Everywhere else

1. In Steam on the desktop, choose **Games > Add a Non-Steam Game to My Library**.
2. Tick **Uchii** and choose **Add Selected Programs**. On Windows, choose **Browse** and pick `uchii.exe` in the folder you unpacked.
3. Start Uchii from Steam once, close it, and restart Steam.

## Open Uchii when Game Mode starts

On SteamOS and Bazzite, Uchii can be the first thing you see. In Game Mode, open **Settings > Home screen** in Uchii and turn on **Open Uchii when Game Mode starts**. It is off at first.

- Steam starts as usual, and then opens Uchii a few seconds later.
- If you start a game faster than that, Uchii stays out of the way.
- It does nothing in Desktop Mode.
- Close Uchii, and you are back in Steam until Game Mode starts again.

The setting only shows once Uchii is in your Steam library. Uchii keeps it as a small file for your own user, `~/.config/systemd/user/uchii-game-mode.service`. Turning it off, or removing Uchii, deletes that file.

## Library art

Uchii gives its own page in Steam a cover, a wide cover, a banner and a logo. It does this every time it starts, so a shortcut you added by hand gets them too.

- Steam only shows them after a restart.
- Uchii never replaces art you chose yourself.
- These pictures are the only thing Uchii ever writes in Steam's folders.

When you remove Uchii on Linux, its pictures go too, unless you changed them since.

## Set the art by hand

If the art did not appear, or you want to set it yourself, save these pictures. Then, in Steam on the desktop:

| | Picture | Where to set it |
|---|---|---|
| Cover | [cover.png](https://github.com/spicybackend/uchii/blob/main/app/steam/cover.png) (600 x 900) | In the library, right-click Uchii > **Manage** > **Set custom artwork** |
| Wide cover | [wide.png](https://github.com/spicybackend/uchii/blob/main/app/steam/wide.png) (920 x 430) | The same, while Uchii is first under **Recent Games** |
| Banner | [hero.png](https://github.com/spicybackend/uchii/blob/main/app/steam/hero.png) (1920 x 620) | On Uchii's page, right-click the banner > **Set Custom Background** |
| Logo | [logo.png](https://github.com/spicybackend/uchii/blob/main/app/steam/logo.png) (640 x 380) | On Uchii's page, right-click the banner > **Set Custom Logo** |
| Icon | [icon.png](https://github.com/spicybackend/uchii/blob/main/packaging/icon.png) (256 x 256) | Right-click Uchii > **Properties** > **Shortcut**, then click the icon |

Art you set this way counts as your own, so Uchii leaves it alone.

## Next

- [Controls](/docs/controls/): the buttons, and touch.
- [Help and problems](/docs/troubleshooting/), if something looks wrong.
