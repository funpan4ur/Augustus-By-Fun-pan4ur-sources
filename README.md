<p align="center">
  <img src="docs/banner.png" alt="OpenAugustus Plus" width="100%">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Minecraft-1.8.9-2b2b2b?style=flat-square" alt="Minecraft 1.8.9">
  <img src="https://img.shields.io/badge/Java-8-2b2b2b?style=flat-square" alt="Java 8">
  <img src="https://img.shields.io/badge/Gradle-9.9-2b2b2b?style=flat-square" alt="Gradle 9.9">
  <img src="https://img.shields.io/badge/telemetry-none-ff4800?style=flat-square" alt="No telemetry">
</p>

<p align="center">
  <a href="#building">Building</a> ·
  <a href="#running">Running</a> ·
  <a href="#issues--suggestions">Issues &amp; Suggestions</a> ·
  <a href="#contributing">Contributing</a> ·
  <a href="#contact">Contact</a>
</p>

OpenAugustus Plus is an improved version of OpenAugustus b4.23.3 with its own fixes, refinements and features. Development continues: more updates are planned, and suggestions and pull requests are welcome.

> **Готовый лаунчер без исходников:** [Augustus By Fun pan4ur](https://github.com/funpan4ur/Augustus-By-Fun-pan4ur/releases/latest) — клиент и встроенная Java 8 в одном архиве.

## About

OpenAugustus is a source reconstruction of the Augustus b4.23.3 client for Minecraft 1.8.9, with OptiFine, Baritone, ViaVersion and WDL built in. OpenAugustus Plus builds on it with interface work, bug fixes and cleanup. Every change is listed in the [commit history](https://github.com/hexwhites/OpenAugustus-Plus/commits/main).

## Building

Requirements: Windows, Git and a JDK 17 or newer, with `JAVA_HOME` pointing to it. Gradle compiles with JDK 21 and targets Java 8; any missing JDK is downloaded automatically.

```bat
git clone https://github.com/hexwhites/OpenAugustus-Plus.git
cd OpenAugustus-Plus
gradlew build
```

The output is `build\libs\OpenAugustus-Plus.jar`.

## Running

```bat
gradlew runClient
```

`runClient` builds the jar and starts it on Java 8 in the `run` folder. Gradle uses an installed Java 8 or downloads one.

To start the jar yourself, use a Java 8 `java.exe`:

```bat
java -jar build\libs\OpenAugustus-Plus.jar
```

- Game files and assets come from `%APPDATA%\.minecraft`. Launch vanilla 1.8.9 once so the 1.8 asset index exists.
- The client starts in offline mode. Log in from the in-game account manager.
- Client data (configs, fonts, shaders and other client files) is stored in the `augustus` folder inside the working directory.
- The music player and the Microsoft WebView login need a Java 8 runtime with JavaFX, such as Oracle Java 8, Zulu 8 FX or Liberica 8 Full. Everything else runs on any Java 8.

## Player launcher (Windows)

`package-release.bat` builds a ready-to-run launcher for people who do not want the source code:

```bat
package-release.bat
```

It produces `dist\AugustusPasta-<version>-win64.zip` containing the client jar, the console launcher and a bundled Eclipse Temurin 8 runtime. Players unpack the ZIP, double-click `AugustusPasta.vbs`, pick `1` (LAUNCH CLIENT) and press Enter — no Java installation required. The launcher writes nothing to the desktop: no shortcuts, no images, just a console menu. Client data lives in the `Augustus By Fun pan4ur` folder next to the launcher.

The old windowed launcher is kept for reference as `AugustusPastaGui.ps1`; it is not shipped in the release.

See [GITHUB-RELEASE.md](GITHUB-RELEASE.md) for publishing that ZIP as a GitHub Release, so the download page contains only the launcher and never the source code.

## Project layout

| Path | Contents |
| --- | --- |
| `src/main/java` | Client source, plus Minecraft 1.8.9, OptiFine, Baritone, ViaVersion, WDL and other bundled code |
| `src/main/resources` | Assets, shaders, natives and third-party licenses |
| `libs/` | Third-party libraries bundled with the original client |
| `docs/` | README images |

## Issues & Suggestions

If you encounter an issue or have a feature suggestion, please [create an issue](https://github.com/hexwhites/OpenAugustus-Plus/issues). For bugs, include the steps to reproduce and your log or crash report.

## Contributing

Pull requests are welcome. Keep each one focused on a single change and make sure `gradlew build` passes.

## Support

If you like the project, star it on GitHub.

## Contact

Questions or collaboration: `hexwhite` or `deathlksr` on Discord.

## Credits

- Augustus by E-sound, DasNeueUpdate, EnZaXD and contributors
- OpenAugustus source reconstruction by yxzero
- OpenAugustus Plus development by LouF and hexwhite, with the help of AI
- OptiFine, Baritone, ViaVersion, ViaBackwards, ViaRewind, ViaLegacy, ViaAprilFools, MinecraftAuth, WDL and JLayer. Their licenses are in `src/main/resources`.

OpenAugustus Plus is not affiliated with Mojang or Microsoft. Follow the rules of the servers you play on.
