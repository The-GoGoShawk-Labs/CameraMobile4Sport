<p align="right">
  🌐 <strong>Language:</strong> <strong>English</strong> | <a href="../../pl/user/TROUBLESHOOTING.md">Polski</a>
</p>

# Troubleshooting (User FAQ)

Quick solutions for the most common issues during match setup, dual-phone pairing, and live streaming.

---

## 1. Dual-Phone Pairing (Phone A ↔ Phone B)

| Symptom | Likely Cause | Fix |
| --- | --- | --- |
| Phone A cannot connect after scanning QR code | Public/hall Wi-Fi has **AP / Client Isolation** enabled (blocks device-to-device traffic) | Enable **Mobile Hotspot** on one phone and connect the second phone to it, then re-pair. |
| Connection drops or shows high latency (`> 300 ms`) | Weak Wi-Fi signal or aggressive Android battery optimization | Keep both phones within clear line-of-sight on a dedicated Hotspot and disable battery optimization for VolleyLive in Android settings. |
| Wrong IP displayed during pairing | VPN or Private DNS tunnel active on the phone | Temporarily disable any VPN before starting the local WebSocket host. |

---

## 2. YouTube Live & RTMP Streaming

| Symptom | Likely Cause | Fix |
| --- | --- | --- |
| "Live streaming is not enabled" error from YouTube | New channel or Live feature never activated | Open **YouTube Studio → Go Live** in a browser to request activation (Google requires 24 hours). |
| YouTube sign-in does not return to the app | Custom browser or missing Chrome Custom Tabs | Ensure Google Chrome is installed/enabled as the default browser handler for Custom Tabs. |
| Stream buffers, drops frames, or disconnects | Upload bandwidth too low for `1080p60` / `6800 kbps` | Lower the preset in **Stream Settings** to `1080p30` (`4500 kbps`) or `720p30` (`2500 kbps`). |
| YouTube Studio warns about GOP / Keyframe interval | Custom preset modified away from YouTube spec | Select one of the built-in **YouTube Live presets** (strict `2.0 s` GOP, H.264 High Profile CBR, AAC 128 kbps). |
| Stream stopped unexpectedly mid-match | Transient cellular/Wi-Fi drop | Tap **RESUME** in the YouTube Live panel — as long as you did not tap **FINISH**, the same YouTube broadcast link stays open. |

---

## 3. Video, Audio & Device Stability

| Symptom | Likely Cause | Fix |
| --- | --- | --- |
| No sound on stream or recording | Microphone muted in app or Android mic permission denied | Check the mic icon / VU meter on Phone A's bottom bar and verify Android **Microphone** permission is granted. |
| Phone overheats during long matches | High brightness + `1080p60` + direct sunlight / charging | Lower screen brightness (use `KADR` clean mode), shade the tripod phone, and switch to `1080p30` or `720p60`. |
| Recording fails to save | Insufficient free storage or ungranted folder permission | Free up storage space and re-select the target folder in **Storage Folder Picker**. |

---

For ADB diagnostics and developer debugging, see [Device Testing Guide](../dev/DEVICE_TESTING_GUIDE.md).
