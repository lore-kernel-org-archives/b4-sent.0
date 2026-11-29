From: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
Date: Sun, 29 Nov 2026 11:27:43 +0400
Subject: [PATCH] ALSA: us144mkii: Do not submit a MIDI URB when there is no
 data
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-s2p-c02-v1-1-b697e1fe317f@mbzuai.ac.ae>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDQyNL3WKjAt1kAyNdQ4NEIwMDSxNj00QLJaDqgqLUtMwKsEnRsRB+cWl
 SVmpyCUi7Um0tAOeKnIhrAAAA
X-Change-ID: 20261129-s2p-c02-10a2009435a8
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 =?utf-8?q?=C5=A0erif_Rami?= <ramiserifpersia@gmail.com>
Cc: Takashi Iwai <tiwai@suse.de>, linux-sound@vger.kernel.org, 
 stable@vger.kernel.org, Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795937264; l=1543;
 i=arina.kharlamova@mbzuai.ac.ae; s=20261123; h=from:subject:message-id;
 bh=Xo3QeaO3jnQzVTvxm6jGR/FFZlKUW4AeCDTf3Ivr24k=;
 b=6aAW/X6VQYf3aPpLShPF9/1nWA3G7fvk+Ot4eiHPTdjjqOVRhqdNC07ipuS8cWa2Wp9IhgLux
 7FkfeqZZb23AIby4n22mmcQwwF/B1eVUUF8EbZRNdo3hZawbX9m3Xfd
X-Developer-Key: i=arina.kharlamova@mbzuai.ac.ae; a=ed25519;
 pk=DzQWwMpUtJvSDuzprqvRdbrC72n4Sq8dW6cq3NRt2Mk=
X-Endpoint-Received: by B4 Relay for arina.kharlamova@mbzuai.ac.ae/20261123 with auth_id=1625
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In tascam_midi_out_work_handler() the "No more data" break sits inside
scoped_guard(), so it only leaves the guarded block and not the while
loop. The URB is then anchored and submitted with the previous buffer
contents and length, without its bit set in midi_out_urbs_in_flight.

Return from the handler instead, as the "no free URBs" case already
does. The guard drops the lock on return.

Fixes: 67afec157fe6 ("ALSA: usb-audio: us144mkii: Add MIDI support and mixer controls")
Cc: stable@vger.kernel.org
Signed-off-by: Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>
---
Found by checks derived from the spec2patch kernel API specifications,
with the help of an AI coding assistant (Claude); I reviewed the
analysis and the fix.
---
 sound/usb/usx2y/us144mkii_midi.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/sound/usb/usx2y/us144mkii_midi.c b/sound/usb/usx2y/us144mkii_midi.c
index 4871797b1670..15299c27dad8 100644
--- a/sound/usb/usx2y/us144mkii_midi.c
+++ b/sound/usb/usx2y/us144mkii_midi.c
@@ -252,7 +252,7 @@ static void tascam_midi_out_work_handler(struct work_struct *work)
 			bytes_to_send = snd_rawmidi_transmit(substream, buf, 8);
 
 			if (bytes_to_send <= 0)
-				break; /* No more data */
+				return; /* No more data */
 
 			if (bytes_to_send < 9)
 				memset(buf + bytes_to_send, 0xfd,

---
base-commit: 25faec9ce61c01fb45abf812a222c5b43c3cd5c5
change-id: 20261129-s2p-c02-10a2009435a8

Best regards,
--  
Arina Kharlamova <arina.kharlamova@mbzuai.ac.ae>

