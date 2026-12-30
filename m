From: Yongzhen Ren <yongzhen.ren.0423@gmail.com>
Subject: [PATCH 0/2] ALSA: usb-audio: Fixes for Lenovo ThinkPad TBT3 Dock
 Gen 2
Date: Wed, 30 Dec 2026 02:11:24 -0500
Message-Id: <20261230-lenovo-tbt3-dock-gen2-v1-0-92ace57bc860@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MTQqAIBBA4avIrBvwJ6K6SrSwnGooNDQkiO6et
 PwW7z2QKDIl6MUDkTInDr5AVQLmzfqVkF0xaKkbpY3Eg3zIAa/pMujCvONKXmM9WdlZ1VjZ1lD
 aM9LC9/8dxvf9AO2MvBJnAAAA
X-Change-ID: 20261230-lenovo-tbt3-dock-gen2-4ba09a16a084
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, Yongzhen Ren <yongzhen.ren.0423@gmail.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798614688; l=3292;
 i=yongzhen.ren.0423@gmail.com; s=20261228; h=from:subject:message-id;
 bh=dEmqFoKjGM7cnLLGQXDeOcuro4w5fMyKi0TZ1gF37Do=;
 b=GneFvqojwR4MbHdcL10ciN/zLprDcrOe4xVW/xaNuLoodYvRSsZpzf/ZKIGaaed5Oh0+LkpM8
 SgEwYEstoqKBLx53bX0zMyoGeeHUvzbK+mLKyc1f7lCbhskGVcTlunN
X-Developer-Key: i=yongzhen.ren.0423@gmail.com; a=ed25519;
 pk=CRKAQZmSd7CkvlmfBRdisfFN44IjL3u1USea610e/V8=
X-Endpoint-Received: by B4 Relay for yongzhen.ren.0423@gmail.com/20261228 with auth_id=2031
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This two-patch series fixes two firmware quirks on the Lenovo ThinkPad
Thunderbolt 3 Dock Gen 2 USB audio interface (17ef:30cf,
"ThinkPad Thunderbolt 3 Dock USB Audio", Full-Speed UAC 2.0), tested on
the latest dock firmware 3.1.82 (CX20985 audio firmware 04-0E-95,
bcdDevice 0.95):

1. Back-to-back class control requests intermittently STALL with -32
   (-EPIPE), causing probe-time mixer reads ("37:0: failed to get
   current value for ch 0 (-32)") and runtime clock queries
   ("cannot get freq (v2/v3): err -32") to fail. Adding
   QUIRK_FLAG_CTL_MSG_DELAY_1M eliminates both errors cleanly.

2. Playback Clock 40's UAC2_CS_RANGE appends two 16-bit truncated rates
   (30464 and 60928 Hz, from 96000 and 192000 Hz) that output complete
   silence and break 96 kHz fallback negotiation. Filtering those two
   rates in parse_uac2_sample_rate_range() restricts playback to the
   working 8000..48000 Hz range (matching Windows 11 usbaudio2.sys
   10.0.26100.10248 on the same dock).

Verified on real 17ef:30cf hardware on Linux 7.0.0 with both patches
built into the module (no 17ef:30cf quirk_flags module parameter):
- Dynamic debug confirmed the builtin table applied CTL_MSG_DELAY_1M
  for 17ef:30cf, and /proc/asound/card3/stream0 listed only
  8000..48000 Hz on both playback altsettings.
- Stress test: 20 USB re-authorizations, 500 rate/altsetting switches,
  and an s2idle suspend/resume cycle (+ 25 post-resume switches and
  audible playback) completed with 0 control/clock errors.

Hardware measurements (17ef:30cf, firmware 3.1.82 / CX20985 04-0E-95,
bcdDevice 0.95, Full-Speed):

Playback Clock 40 CS_RANGE (wNumSubRanges = 7; Capture Clock 39 has 5:
8000, 16000, 32000, 44100, 48000 Hz):
  [0] 8000  (0x00001f40) -> audible (aplay S16_LE)
  [1] 16000 (0x00003e80) -> audible (aplay S16_LE)
  [2] 32000 (0x00007d00) -> audible (aplay S16_LE)
  [3] 44100 (0x0000ac44) -> audible (aplay S16_LE)
  [4] 48000 (0x0000bb80) -> audible (aplay S16_LE & S24_3LE)
  [5] 30464 (0x00007700) -> GET_CUR=24000 Hz, silent (aplay)
  [6] 60928 (0x0000ee00) -> GET_CUR=48000 Hz, silent (aplay)

Direct usbdevfs SET_CUR/GET_CUR & isochronous playback:
  48000 Hz  -> GET_CUR=48000 Hz, audible (16-bit & 24-bit, 0 URB errors)
  96000 Hz  -> GET_CUR=96000 Hz, silent  (16-bit & 24-bit, 0 URB errors)
  192000 Hz -> GET_CUR=96000 Hz, clamped (exceeds 384/576 B max packet)

Control-message delay comparison (quirk_flags, 5x re-auth + 50 switches):
  baseline         -> 39x "cannot get freq (-32)", 4/5 "37:0 (-32)"
  CTL_MSG_DELAY_1M ->  0x "cannot get freq (-32)", 0/5 "37:0 (-32)"
  CTL_MSG_DELAY_5M ->  0x "cannot get freq (-32)", 0/5 "37:0 (-32)"
  (IFACE_DELAY alone still fails 37:0 probe reads 5/5 times.)

Signed-off-by: Yongzhen Ren <yongzhen.ren.0423@gmail.com>
---
Yongzhen Ren (2):
      ALSA: usb-audio: Add CTL_MSG_DELAY_1M quirk for ThinkPad TBT3 Dock Gen 2
      ALSA: usb-audio: Filter truncated sample rates on ThinkPad TBT3 Dock Gen 2

 sound/usb/format.c | 9 +++++++++
 sound/usb/quirks.c | 2 ++
 2 files changed, 11 insertions(+)
---
base-commit: e98de5351ed1f153c653cd434b09554201607764
change-id: 20261230-lenovo-tbt3-dock-gen2-4ba09a16a084

Best regards,
-- 
Yongzhen Ren <yongzhen.ren.0423@gmail.com>

