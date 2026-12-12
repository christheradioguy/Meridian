# Meridian – a dual time zone watch face for the Garmin Instinct 2S

A watch face for the Garmin Instinct 2S / 2S Solar modelled on the stock face, except the
subscreen circle shows a **second time zone you choose** instead of always showing UTC.

```
 TUE 8          ( LON )      date + time            circle: second time zone
 4:50           ( 4:50)
 steps          battery % or days left
 sunrise        sunset       calculated on the watch from the last GPS fix
 notifications  elevation
```

- All times follow the watch's 12/24-hour setting.
- Cities use the watch's own time-zone database, so daylight saving time is handled automatically.
- Sunrise/sunset use the last known position; the face never turns GPS on. They show `--:--`
  until the watch has had a GPS fix at least once (e.g. after any GPS activity).
- Light (default) or dark background.

![screenshot](store/screenshot-display.png)

Pull requests welcome!  If you would like to have a feature, please submit a pull request and I would be happy to review or incorporate it!

## Settings

**On the watch** (works for any install, no phone needed):
hold **MENU** → **Watch Face** → **Meridian** → **Customize**

- **Time zone**: pick one of 24 cities, or **Custom offset** for a fixed UTC offset
  (UTC-12 … UTC+14 in half hours, plus +5:45, +8:45, +12:45; no daylight saving).
- **Dark background**: on/off.
- **Battery in days**: show the watch's days-remaining estimate (e.g. `12d`) instead of percent.

**From the phone** (only when installed from the Connect IQ store): the same options in
Garmin Connect, plus a custom label (up to 4 characters) for the circle.

To add a city, add an entry to `source/Cities.mc` and a matching `listEntry`/string in
`resources/settings/settings.xml` and `resources/strings/strings.xml` (the indexes must line up).

## Building

### 1. Install the Connect IQ SDK
1. Install a Java runtime (17 or newer).
2. Download the [Connect IQ SDK Manager](https://developer.garmin.com/connect-iq/sdk/), sign in
   with a Garmin account, then download the latest SDK and the **Instinct 2S** device.
3. Optional: install the **Monkey C** extension for VS Code, which wraps the steps below.

### 2. Create a developer key (once)
Apps must be signed. Generate your own key and keep it safe: updates to an installed app must be
signed with the same key. **Never commit it.**

```bash
openssl genrsa -out developer_key.pem 4096
openssl pkcs8 -topk8 -inform PEM -outform DER -in developer_key.pem -out developer_key.der -nocrypt
rm developer_key.pem
```

(In VS Code: *Monkey C: Generate a Developer Key*.)

### 3. Build
With the SDK's `bin` directory on your `PATH`:

```bash
monkeyc -d instinct2s -f monkey.jungle -o bin/Meridian.prg -y /path/to/developer_key.der
```

(In VS Code: *Monkey C: Build for Device* → Instinct 2S.)

To try it in the simulator first:

```bash
connectiq &                               # start the simulator
monkeydo bin/Meridian.prg instinct2s
```

To build a store package (`.iq`) instead: `monkeyc -e -r -f monkey.jungle -o bin/Meridian.iq -y /path/to/developer_key.der`.
A store release needs its own app ID in `manifest.xml`.

## Installing via USB

1. Plug the watch into your computer with its charging cable and wait about **30 seconds**:
   the watch connects in a temporary mode first, then switches to storage mode.
2. Open the watch's storage:
   - **Windows**: it appears in File Explorer (as a drive, or under *This PC* as a device).
   - **macOS**: if it doesn't appear in Finder, the watch is in MTP mode. Use
     [OpenMTP](https://openmtp.ganeshrvel.com/) and quit Garmin Express first.
   - **Linux**: in mass storage mode it shows up as a small (~18 MB) disk with no partitions:
     ```bash
     lsblk                                  # find it, e.g. sdb
     sudo mkdir -p /mnt/garmin
     sudo mount /dev/sdb /mnt/garmin        # the whole disk, not sdb1
     ```
     In MTP mode, use your file manager or `jmtpfs`.

     You can set the watch's USB mode under MENU → System → USB Mode.
3. Copy `bin/Meridian.prg` into `GARMIN/APPS/`, directly in that folder, not in a subfolder.
4. **Eject/unmount before unplugging** (on Linux: `sync && sudo umount /mnt/garmin`) so the copy
   isn't lost.
5. On the watch: hold **MENU** → **Watch Face** → **Meridian** → **Apply**.

To update, copy the new `.prg` over the old one (settings are kept). To uninstall, switch to
another face and delete `GARMIN/APPS/Meridian.prg`. If you later install the store version,
delete the USB-installed copy first.

## License

[MIT](LICENSE)
