# yi-hack UniFi-Lite for Yi 1080p Home (y20)

**Custom firmware that turns the Yi 1080p Home camera into a reliable RTSP / ONVIF camera for Ubiquiti UniFi Protect, with no Yi cloud.**

UniFi-Lite is a slimmed-down build of [alienatedsec/yi-hack-v5](https://github.com/alienatedsec/yi-hack-v5) (itself based on roleoroleo's yi-hack-v5) for Yi cameras with the HiSilicon chip. It removes features a UniFi Protect camera doesn't need, fixes RTSP and ONVIF settings, and locks the important services on.

## Supported cameras

| Camera | Model code | Chip | Tested Yi firmware | Package |
|---|---|---|---|---|
| Yi 1080p Home | y20 (`yi_home_1080p`) | HiSilicon | 2.1.0.0E_202607211626 | `yi_home_1080p_0.4.3-unifi-<build>.tgz` |

Other yi-hack-v5 models may work with a matching official release (see below) but have not been tested.

Looking for the **Yi Pro 2K Home (y623)** or **Yi Outdoor 1080p (h30ga)**? See the sister project [yi-hack-unifi-lite-allwinner](https://github.com/rat9/yi-hack-unifi-lite-allwinner).

## What UniFi-Lite changes

- **UniFi Protect ready:** RTSP plus ONVIF (device, media, motion events, WS-Discovery), so Protect finds and adopts the camera as a third-party ONVIF camera.
- **RTSP fix:** RTSP now starts for every stream setting (a bug in the base firmware left it off for some).
- **No Yi cloud:** cloud and the Yi app connection are off and locked off.
- **Fewer moving parts:** MQTT, FTP push, cron and update checks are removed, which matters on a camera with about 30 MB of free memory.
- **Status page:** CPU, memory, load average, Wi-Fi signal, SD card, temperature, uptime and a list of every connection to the camera.
- **Dark mode** web interface by default.
- **Web updater:** Maintenance → Upload & Install a new `.tgz` without removing the SD card. The new version is staged and swapped in at the next boot; your settings are kept.
- **Safe upgrades:** old config files copied onto a new card only contribute the login, timezone and image rotation; leftover legacy settings are ignored.
- A camera without a name gets `yi-<last 4 of MAC>` instead of `(none)`.
- SSH, telnet and FTP are off by default.

## Install

**Camera with stock Yi firmware (first install):**

1. Download the package from [Releases](../../releases).
2. Format a microSD card as FAT32 and unpack the `.tgz`. Copy the contents of the `yi_home_1080p` folder (`home_y20`, `rootfs_y20`, `yi-hack-v5`) to the root of the card.
3. Put the card in the camera and power it on. It flashes itself and reboots; this takes a few minutes.
4. Once the web page at `http://<camera-ip>/` works, delete `home_y20` and `rootfs_y20` from the card so the camera doesn't flash again.
5. Set a login, timezone and camera name, then add the camera to UniFi Protect as a third-party ONVIF camera.

For Wi-Fi setup on a new camera, follow the [yi-hack-v5 wiki](https://github.com/alienatedsec/yi-hack-v5/wiki).

**Camera already running yi-hack-v5:** replace only the `yi-hack-v5` folder on the card, or use Maintenance → Upload & Install.

## Build

This project does not cross-compile. `build_unifi.sh` takes the official yi-hack-v5 release for the camera, overlays the UniFi-Lite scripts, settings and web interface, and writes a new package:

```sh
git clone https://github.com/rat9/yi-hack-unifi-lite-y20
cd yi-hack-unifi-lite-y20
# download and unpack yi_home_1080p_0.4.3.tgz from alienatedsec/yi-hack-v5 releases
./scripts/build_unifi.sh /path/to/yi_home_1080p
# -> out/yi_home_1080p_0.4.3-unifi-<build>.tgz
```

## Credits

UniFi-Lite stands entirely on the work of others:

- **[alienatedsec](https://github.com/alienatedsec)**: [yi-hack-v5](https://github.com/alienatedsec/yi-hack-v5), the base of this project and the source of the official release binaries.
- **[roleoroleo](https://github.com/roleoroleo)**: the original yi-hack-v5, [onvif_simple_server](https://github.com/roleoroleo/onvif_simple_server) and the rest of the yi-hack family.
- Everyone who contributed to the upstream projects. The original README is kept as [README.upstream.md](README.upstream.md).

Not affiliated with Yi Technology, Kami Vision or Ubiquiti. Use at your own risk.

## License

GPL-3.0, as in the upstream project. See [LICENSE](LICENSE).

---

Keywords: yi-hack, yi hack, yi-hack-v5, Yi 1080p Home, YI Home 1080p, y20, yi_home_1080p, HiSilicon, UniFi Protect, Ubiquiti, ONVIF, RTSP, third-party camera, custom firmware, no cloud, local only, self-hosted camera.
