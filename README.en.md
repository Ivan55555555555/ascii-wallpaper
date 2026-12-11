# ASCII Wallpaper

Turns a photo into ASCII art and sets it as your Windows desktop wallpaper.

The wallpaper is static: the program closes after setting it and does not stay in RAM.

## Usage

1. Download `ascii_wallpaper.bat`.
2. Drag a photo onto the file, or double-click it and pick a photo.
3. Wait until the window closes.

Requires Windows 10/11 and the built-in PowerShell, nothing to install. Formats: JPG, PNG, BMP, GIF.

If SmartScreen warns you, review the code (the file opens in Notepad), then click "More info" → "Run anyway".

## How it works

The photo is cropped to the primary screen's aspect ratio, and the brightness of each area is replaced with a character. The result is saved to `%LOCALAPPDATA%\AsciiWallpaper` and set as the wallpaper.

## Features

A window with preview (interface in Russian). Styles: color, matrix, amber, black and white, neon, ice, fire, sunset, rainbow, sepia, purple, custom color and custom background. Characters: classic, blocks, 0 and 1, Braille dots, your name, detailed ramp, dots, katakana, HEX, math symbols. Edges, brightness, contrast and auto contrast. Different photos per monitor, slideshow, wallpaper restore, setting the lock screen picture, right-click menu item (under "Show more options" on Windows 11).

The menu item and slideshow are turned on and off with their checkbox and the "Поставить на обои" (set wallpaper) button. Settings and a copy of the program are stored in `%LOCALAPPDATA%\AsciiWallpaper`.

## Video

The "Видео в ASCII-обои" (video to ASCII wallpaper) button turns a clip into an ASCII animation (mp4). It needs [ffmpeg](https://ffmpeg.org) (`winget install Gyan.FFmpeg`) and the free [Lively Wallpaper](https://www.rocksdanister.com/lively/), which plays the video on the desktop.

Rendering is slow because every frame is drawn separately, so the defaults are 10 fps and the first 10 seconds. Increase the symbol size to speed it up. Unlike static wallpapers, video wallpapers run constantly and use Lively's resources.

---

[![Русский](https://img.shields.io/badge/lang-Русский-blue)](README.md)
[![Українська](https://img.shields.io/badge/lang-Українська-yellow)](README.uk.md)
[![English](https://img.shields.io/badge/lang-English-red)](README.en.md)