From: Philipp Stadler <ansysic@gmail.com>
Date: Thu, 31 Dec 2026 00:18:52 +0100
Subject: [PATCH] ALSA: usb-audio: Fix transfer directions in Mbox 2 setup
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-mbox2-setup-direction-v1-1-b5f47005a5bc@gmail.com>
X-B4-Tracking: v=1; b=H4sIAFuRNWsC/yWMQQqDQAwAvyI5G3CjVepXxIO7pjaFqmxUBPHvp
 vY4MDMHKEdhhTo5IPImKtNo4NIEwrsbB0bpjYEyKh3lDr9+2gmVl3XGXiKHxQp8ZIUjDlRV/gn
 WzpFfst/fpv2zrv5j9m8G53kB8zZ0fXkAAAA=
X-Change-ID: 20261231-mbox2-setup-direction-50412ec277b9
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Philipp Stadler <ansysic@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798672738; l=3446;
 i=ansysic@gmail.com; s=mbox2; h=from:subject:message-id;
 bh=l6gq+HNY2SnwqWuP5BcZ2lkt1Rn1KOHIKL0NBhZi06Y=;
 b=V5UZsjy7cq3H7mLdnv4izWCbrmEaca1pEwoA0TgynahG/vPpG4CebLDHtXYdbDvs6plCWH8ly
 O6u8oPppobPCM/ngXPTd7mprxXWpo+XU4GRMBin+vBMa+sO1zs/Peln
X-Developer-Key: i=ansysic@gmail.com; a=ed25519;
 pk=u3WJuolMbga/3MqoVb6vhOZKY9UzDtiPYsO5B4v5lyY=
X-Endpoint-Received: by B4 Relay for ansysic@gmail.com/mbox2 with auth_id=2055
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mbox2_setup_48_24_magic() mixes up the pipes and buffers of all four
control messages it sends.

The first one is a class request to set the sampling frequency of
endpoint 0x85 (bRequestType 0x22, host to device), but it uses a receive
pipe and the uninitialized temp[] buffer. The USB core follows
bRequestType, so three bytes of kernel stack are sent to the device
instead of the sample rate. The other three read the frequency back
(bRequestType 0xa2, device to host), but use a send pipe and the buffer
holding the rate to be set.

As the pipe doesn't match the request, this also triggers a warning when
the device is plugged in:

  usb 1-1: BOGUS control dir, pipe 80000280 doesn't match bRequestType 22
  WARNING: drivers/usb/core/urb.c:419 at usb_submit_urb+0x5bd/0x670

The warning was also reported by an owner of the device, together with
silent playback (see the link). Whether this patch restores playback
is not known.

Send the sample rate in the first message, read the current rates into
temp[] in the others, and use the matching pipes. The requests seen by
the device stay the same, except that the first one now carries 48000 Hz.

Tested with an emulated device only, not with a real Mbox 2. On mainline
(v7.4 plus merges, f69035c81d74) the device received ff ff ff with
CONFIG_INIT_STACK_NONE=y and 00 00 00 with CONFIG_INIT_STACK_ALL_ZERO=y.
With this patch it receives 80 bb 00 in both cases and the warning is
gone.

Link: https://bugzilla.kernel.org/show_bug.cgi?id=222453
Fixes: cb99864d40e4 ("ALSA: usb-audio: Support for Digidesign Mbox 2 USB sound card:")
Signed-off-by: Philipp Stadler <ansysic@gmail.com>
---
The device used for testing is emulated, so a test on a real Mbox 2 would
be welcome. The test script is available to the maintainers on request.
---
 sound/usb/quirks.c | 17 +++++++++--------
 1 file changed, 9 insertions(+), 8 deletions(-)

diff --git a/sound/usb/quirks.c b/sound/usb/quirks.c
index c6dbe5457..5aed67950 100644
--- a/sound/usb/quirks.c
+++ b/sound/usb/quirks.c
@@ -947,7 +947,7 @@ static int snd_usb_nativeinstruments_boot_quirk(struct usb_device *dev)
 static void mbox2_setup_48_24_magic(struct usb_device *dev)
 {
 	u8 srate[3];
-	u8 temp[12];
+	u8 temp[3];
 
 	/* Choose 48000Hz permanently */
 	srate[0] = 0x80;
@@ -955,14 +955,15 @@ static void mbox2_setup_48_24_magic(struct usb_device *dev)
 	srate[2] = 0x00;
 
 	/* Send the magic! */
+	snd_usb_ctl_msg(dev, usb_sndctrlpipe(dev, 0),
+			0x01, 0x22, 0x0100, 0x0085, &srate, 0x0003);
+	/* Read back the rates, the values are not used */
 	snd_usb_ctl_msg(dev, usb_rcvctrlpipe(dev, 0),
-		0x01, 0x22, 0x0100, 0x0085, &temp, 0x0003);
-	snd_usb_ctl_msg(dev, usb_sndctrlpipe(dev, 0),
-		0x81, 0xa2, 0x0100, 0x0085, &srate, 0x0003);
-	snd_usb_ctl_msg(dev, usb_sndctrlpipe(dev, 0),
-		0x81, 0xa2, 0x0100, 0x0086, &srate, 0x0003);
-	snd_usb_ctl_msg(dev, usb_sndctrlpipe(dev, 0),
-		0x81, 0xa2, 0x0100, 0x0003, &srate, 0x0003);
+			0x81, 0xa2, 0x0100, 0x0085, &temp, 0x0003);
+	snd_usb_ctl_msg(dev, usb_rcvctrlpipe(dev, 0),
+			0x81, 0xa2, 0x0100, 0x0086, &temp, 0x0003);
+	snd_usb_ctl_msg(dev, usb_rcvctrlpipe(dev, 0),
+			0x81, 0xa2, 0x0100, 0x0003, &temp, 0x0003);
 	return;
 }
 

---
base-commit: f69035c81d74357401522b7e4275fa6d7f482a85
change-id: 20261231-mbox2-setup-direction-50412ec277b9

Best regards,
--  
Philipp Stadler <ansysic@gmail.com>

