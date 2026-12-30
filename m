From: Yongzhen Ren <yongzhen.ren.0423@gmail.com>
Date: Wed, 30 Dec 2026 02:11:25 -0500
Subject: [PATCH 1/2] ALSA: usb-audio: Add CTL_MSG_DELAY_1M quirk for
 ThinkPad TBT3 Dock Gen 2
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-lenovo-tbt3-dock-gen2-v1-1-92ace57bc860@gmail.com>
References: <20261230-lenovo-tbt3-dock-gen2-v1-0-92ace57bc860@gmail.com>
In-Reply-To: <20261230-lenovo-tbt3-dock-gen2-v1-0-92ace57bc860@gmail.com>
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, Yongzhen Ren <yongzhen.ren.0423@gmail.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798614688; l=1996;
 i=yongzhen.ren.0423@gmail.com; s=20261228; h=from:subject:message-id;
 bh=uQ6h7ivKSPpgBqvmc41fIm8TjTeewpNDNBt6CBIlPZE=;
 b=cNeP2ltITp7BUSxeQPvfTRdkdNF8ZAcfH76vL1KQ8BBsop4noNcrzkm0Fp38cj872ahKrR4Cd
 URhucHrN9cuChh8sorqb0cUh7HZ0VynbAjnPSqpR9bmr3CceQdtTGfR
X-Developer-Key: i=yongzhen.ren.0423@gmail.com; a=ed25519;
 pk=CRKAQZmSd7CkvlmfBRdisfFN44IjL3u1USea610e/V8=
X-Endpoint-Received: by B4 Relay for yongzhen.ren.0423@gmail.com/20261228 with auth_id=2031
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Lenovo ThinkPad Thunderbolt 3 Dock Gen 2 (USB audio 17ef:30cf,
"ThinkPad Thunderbolt 3 Dock USB Audio", bcdDevice 0.95) intermittently
STALLs (-32 / -EPIPE) on back-to-back UAC2 class control requests,
producing kernel warnings during probe and playback rate/format changes:

  usb ...: 37:0: failed to get current value for ch 0 (-32)
  usb ...: 2:1: cannot get freq (v2/v3): err -32
  usb ...: 2:2: cannot get freq (v2/v3): err -32

Direct usbdevfs probing confirms the firmware implements GET_CUR on
Clock 39/40 and Unit 37, but needs a brief delay between consecutive
class control requests to respond cleanly.

Add QUIRK_FLAG_CTL_MSG_DELAY_1M for 17ef:30cf. CTL_MSG_DELAY_5M works
equally well; 1M is the smallest effective delay. IFACE_DELAY alone does
not help, as the probe-time mixer reads still fail.

Tested on Linux 7.0.0: without the quirk, 5 USB re-authorizations and 50
rate/altsetting switches produced 39 "cannot get freq (-32)" and 4/5
"37:0 (-32)" errors. With the quirk built into snd-usb-audio, 20 USB
re-authorizations, 500 rate/altsetting switches, and a suspend/resume
cycle (+ 25 post-resume switches and playback) all completed with 0
errors.

Cc: stable@vger.kernel.org
Signed-off-by: Yongzhen Ren <yongzhen.ren.0423@gmail.com>
---
 sound/usb/quirks.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/sound/usb/quirks.c b/sound/usb/quirks.c
index c6dbe5457..992c62bc1 100644
--- a/sound/usb/quirks.c
+++ b/sound/usb/quirks.c
@@ -2767,6 +2767,8 @@ static const struct usb_audio_quirk_flags_table quirk_flags_table[] = {
 		   QUIRK_FLAG_DISABLE_AUTOSUSPEND),
 	DEVICE_FLG(0x17ef, 0x3083, /* Lenovo TBT3 dock */
 		   QUIRK_FLAG_GET_SAMPLE_RATE),
+	DEVICE_FLG(0x17ef, 0x30cf, /* Lenovo ThinkPad TBT3 Dock Gen 2 */
+		   QUIRK_FLAG_CTL_MSG_DELAY_1M),
 	DEVICE_FLG(0x1852, 0x5062, /* Luxman D-08u */
 		   QUIRK_FLAG_ITF_USB_DSD_DAC | QUIRK_FLAG_CTL_MSG_DELAY),
 	DEVICE_FLG(0x1852, 0x5065, /* Luxman DA-06 */

-- 
2.53.0

