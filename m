From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 30 Dec 2026 21:53:32 -0600
Subject: [PATCH] ALSA: usx2y: Release the URBs when the format or rate
 changes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-kbug-v159-v1-1-6fd0b4b3ab8a@illinois.edu>
X-B4-Tracking: v=1; b=H4sIALvRNWsC/yXM3wpAMBSA8VfRubbaJsefV5GLjYNDoQ0peXfD5
 a++vgs8OSYPZXSBo4M9L3OAiiNoBjP3JLgNBi01Kp1IMdm9F4dKC5EZk6JExCy3EPrVUcfn96r
 q3363IzXbO4D7fgBuyZFTbQAAAA==
X-Change-ID: 20261230-kbug-v159-7aa56066678b
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, stable@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798689212; l=5150;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=heeF0ojWBwsb00Ye0wZ7d2LDTciM0driVFIZi5f9OMM=;
 b=S9LZhLQwXHrFkvO+BTav/8+d/9jt6U9r66HGajcTBLZC88jOFCo4GI1o3KDnkB22bsJD1TPXU
 gskoTzaPco/Bnxw1z7t5o5ba1jDNFQMKkFsLU5RSLrnrTDZjr/ThxOu
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

snd_usx2y_pcm_prepare() applies the format and rate only while the
capture pipe is not yet running. A second hw_params without hw_free
leaves it running, so changing S24_3LE to S16_LE keeps the 6-byte stride
for a buffer now sized at 4 bytes per frame, and the capture copy writes
past the PCM buffer.

Release the URBs when the format or rate differs, so prepare reapplies
them against buffers that fit. Kill every URB before freeing any, since
one direction's completion may submit the other's. Re-check against the
running substreams first, to reject a conflicting request rather than
tear a stream down.

Found by a formal verification tool (CN) and AI-assisted code review.

Fixes: 1da177e4c3f41 ("Linux-2.6.12-rc2")
Cc: stable@vger.kernel.org
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code),
then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1), no new warnings;
  checkpatch.pl --strict clean.
- Tested under KASAN in QEMU with an emulated US-122: the S24_3LE then
  S16_LE hw_params sequence without hw_free reports an out-of-bounds
  write in usx2y_urb_capt_retire() without the patch and is clean with
  it. Playback, the rate-only change and concurrent hw_params were not
  tested at runtime.
---
 sound/usb/usx2y/usbusx2yaudio.c | 73 +++++++++++++++++++++++++++++++++--------
 1 file changed, 60 insertions(+), 13 deletions(-)

diff --git a/sound/usb/usx2y/usbusx2yaudio.c b/sound/usb/usx2y/usbusx2yaudio.c
index ef24c3ec690f..af1269c307c2 100644
--- a/sound/usb/usx2y/usbusx2yaudio.c
+++ b/sound/usb/usx2y/usbusx2yaudio.c
@@ -417,6 +417,38 @@ static void usx2y_urbs_release(struct snd_usx2y_substream *subs)
 	subs->tmpbuf = NULL;
 }
 
+/*
+ * stop all substreams and release their urbs
+ *
+ * A completion of one direction may submit an urb of the other one, so kill
+ * all urbs once before usx2y_urbs_release() kills and frees them.
+ */
+static void usx2y_urbs_release_all(struct usx2ydev *usx2y)
+{
+	struct snd_usx2y_substream *subs;
+	int s, u;
+
+	for (s = 0; s < 4; s++) {
+		subs = usx2y->subs[s];
+		if (subs)
+			atomic_set(&subs->state, STATE_STOPPED);
+	}
+	for (s = 0; s < 4; s++) {
+		subs = usx2y->subs[s];
+		if (subs) {
+			for (u = 0; u < NRURBS; u++)
+				usb_kill_urb(subs->urb[u]);
+		}
+	}
+	for (s = 0; s < 4; s++) {
+		subs = usx2y->subs[s];
+		if (subs) {
+			usx2y_urbs_release(subs);
+			subs->completed_urb = NULL;
+		}
+	}
+}
+
 /*
  * initialize a substream's urbs
  */
@@ -775,24 +807,19 @@ static int usx2y_format_set(struct usx2ydev *usx2y, snd_pcm_format_t format)
 }
 
 
-static int snd_usx2y_pcm_hw_params(struct snd_pcm_substream *substream,
-				   struct snd_pcm_hw_params *hw_params)
+/*
+ * all pcm substreams off one usx2y have to operate at the same rate & format
+ */
+static int usx2y_check_params(struct usx2ydev *usx2y,
+			      struct snd_pcm_substream *substream,
+			      snd_pcm_format_t format, unsigned int rate)
 {
-	unsigned int		rate = params_rate(hw_params);
-	snd_pcm_format_t	format = params_format(hw_params);
-	struct snd_card *card = substream->pstr->pcm->card;
-	struct usx2ydev	*dev = usx2y(card);
 	struct snd_usx2y_substream *subs;
 	struct snd_pcm_substream *test_substream;
 	int i;
 
-	guard(mutex)(&usx2y(card)->pcm_mutex);
-	dev_dbg(&dev->dev->dev, "%s(%p, %p)\n", __func__, substream, hw_params);
-	/* all pcm substreams off one usx2y have to operate at the same
-	 * rate & format
-	 */
-	for (i = 0; i < dev->pcm_devs * 2; i++) {
-		subs = dev->subs[i];
+	for (i = 0; i < usx2y->pcm_devs * 2; i++) {
+		subs = usx2y->subs[i];
 		if (!subs)
 			continue;
 		test_substream = subs->pcm_substream;
@@ -810,6 +837,19 @@ static int snd_usx2y_pcm_hw_params(struct snd_pcm_substream *substream,
 	return 0;
 }
 
+static int snd_usx2y_pcm_hw_params(struct snd_pcm_substream *substream,
+				   struct snd_pcm_hw_params *hw_params)
+{
+	unsigned int		rate = params_rate(hw_params);
+	snd_pcm_format_t	format = params_format(hw_params);
+	struct snd_card *card = substream->pstr->pcm->card;
+	struct usx2ydev	*dev = usx2y(card);
+
+	guard(mutex)(&usx2y(card)->pcm_mutex);
+	dev_dbg(&dev->dev->dev, "%s(%p, %p)\n", __func__, substream, hw_params);
+	return usx2y_check_params(dev, substream, format, rate);
+}
+
 /*
  * free the buffer
  */
@@ -858,6 +898,13 @@ static int snd_usx2y_pcm_prepare(struct snd_pcm_substream *substream)
 	dev_dbg(&usx2y->dev->dev, "%s(%p)\n", __func__, substream);
 
 	guard(mutex)(&usx2y->pcm_mutex);
+	if (usx2y->format != runtime->format || usx2y->rate != runtime->rate) {
+		err = usx2y_check_params(usx2y, substream, runtime->format,
+					 runtime->rate);
+		if (err < 0)
+			return err;
+		usx2y_urbs_release_all(usx2y);
+	}
 	usx2y_subs_prepare(subs);
 	// Start hardware streams
 	// SyncStream first....

---
base-commit: 48f4c2276a92de7f89ecd1dd1c6609bd20658ed3
change-id: 20261230-kbug-v159-7aa56066678b

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

