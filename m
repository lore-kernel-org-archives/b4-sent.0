From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Sun, 13 Dec 2026 18:40:25 +0800
Subject: [PATCH] ALSA: usx2y: Check the playback descriptors from the
 shared memory
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-usx2y-play-desc-v1-1-1882a972a517@gmail.com>
X-B4-Tracking: v=1; b=H4sIABh2HmsC/12Myw6CMBBFf4XM2knsQxb+inExLaMMIZV0hEAI/
 26rO5fnPs4OyllY4drskHkRlVcqYE4NxJ7Sk1G6wmDPtjXWOJx1tRtOI23YsUa8+JaIvQvsPJT
 XlPkh69d4u/9Y5zBwfFdNXQRSxpApxb5G/8Jaw3F8AJ8w2sWaAAAA
X-Change-ID: 20261213-usx2y-play-desc-546aae43be34
To: Takashi Iwai <tiwai@suse.com>, Jaroslav Kysela <perex@perex.cz>
Cc: linux-sound@vger.kernel.org, Maoyi Xie <maoyixie.tju@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797158424; l=3017;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=dKQ0Ff+z+4jA/h2iZ8ZvfxBw5ITapf3kUBMvONbKazs=;
 b=Ix9LPSRdri+1zKHx/7Oli1WtWYokPYEFFEU3QEMLN0wWnpPwBCc8OnX4unIisifW1IAkYwRt7
 vhHGpwrXmraAn9u6g5lhfKlwYN7LUgoKClGFOglql3c5kx1K7cKHWTE
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

usx2y_hwdep_urb_play_prepare() fills the iso frame descriptors of a
playback URB from the hwdep PCM shared memory, which user space maps
writable. It indexes captured_iso[] with playback_iso_head without a
range check. It checks the length but reads it again for the
descriptor, and it does not check the offset. A process that can open
the hwdep device can make the kernel read past captured_iso[] and
clear memory past the playback buffer.

Read the head, offset and length once, check them, and return -EPIPE
as for a bad length.

Noticed during an LLM-assisted review of a report from a CodeQL-based
static analysis tool. Reproduced in a userspace harness under
AddressSanitizer. Not tested on hardware.

Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Cc: stable@vger.kernel.org
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 sound/usb/usx2y/usx2yhwdeppcm.c | 23 ++++++++++++++++-------
 1 file changed, 16 insertions(+), 7 deletions(-)

diff --git a/sound/usb/usx2y/usx2yhwdeppcm.c b/sound/usb/usx2y/usx2yhwdeppcm.c
index 6bdb578eae0f..d6f688377951 100644
--- a/sound/usb/usx2y/usx2yhwdeppcm.c
+++ b/sound/usb/usx2y/usx2yhwdeppcm.c
@@ -117,20 +117,29 @@ static int usx2y_hwdep_urb_play_prepare(struct snd_usx2y_substream *subs,
 
 	count = 0;
 	for (pack = 0; pack < nr_of_packs(); pack++) {
+		int head = READ_ONCE(shm->playback_iso_head);
+		int offset, length;
+
+		if (head < 0 || head >= ARRAY_SIZE(shm->captured_iso))
+			return -EPIPE;
+		offset = READ_ONCE(shm->captured_iso[head].offset);
+		length = READ_ONCE(shm->captured_iso[head].length);
 		/* calculate the size of a packet */
-		counts = shm->captured_iso[shm->playback_iso_head].length / usx2y->stride;
+		counts = length / usx2y->stride;
 		if (counts < 43 || counts > 50) {
 			dev_err(&usx2y->dev->dev, "should not be here with counts=%i\n", counts);
 			return -EPIPE;
 		}
+		if (offset < 0 || offset > SSS - length)
+			return -EPIPE;
 		/* set up descriptor */
-		urb->iso_frame_desc[pack].offset = shm->captured_iso[shm->playback_iso_head].offset;
-		urb->iso_frame_desc[pack].length = shm->captured_iso[shm->playback_iso_head].length;
+		urb->iso_frame_desc[pack].offset = offset;
+		urb->iso_frame_desc[pack].length = length;
 		if (atomic_read(&subs->state) != STATE_RUNNING)
-			memset((char *)urb->transfer_buffer + urb->iso_frame_desc[pack].offset, 0,
-			       urb->iso_frame_desc[pack].length);
-		if (++shm->playback_iso_head >= ARRAY_SIZE(shm->captured_iso))
-			shm->playback_iso_head = 0;
+			memset((char *)urb->transfer_buffer + offset, 0, length);
+		if (++head >= ARRAY_SIZE(shm->captured_iso))
+			head = 0;
+		shm->playback_iso_head = head;
 		count += counts;
 	}
 	urb->transfer_buffer_length = count * usx2y->stride;

---
base-commit: 443056e0eb0c52be46f7a54fc0e436d6cbbde09a
change-id: 20261213-usx2y-play-desc-546aae43be34

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

