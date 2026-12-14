From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Mon, 14 Dec 2026 19:13:12 +0800
Subject: [PATCH] ALSA: usx2y: Submit the playback URB in hwdep PCM mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-usx2y-hwdep-play-submit-v1-1-d0d465a4a1f2@gmail.com>
X-B4-Tracking: v=1; b=H4sIAEfPH2sC/3WMQQrCMBBFr1Jm7YAJpYJXEReTZDQjGkOm1ZbSu
 5vo2uX7vP9WUC7CCsduhcIvUXmmCmbXgY+UrowSKoPd28FY0+Oks10wvgNnzHdaUCf3kBEtDcE
 eAnEfDNR3LnyR+Vs+nX9czRv7seWa4UgZXaHkY5v+hZsG2/YB8CZ7S6oAAAA=
X-Change-ID: 20261214-usx2y-hwdep-play-submit-2a6d27dae4d1
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: Maoyi Xie <maoyixie.tju@gmail.com>, linux-sound@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797246792; l=1580;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=9FytNNJx1g5Ckqan+aJtQCloEqKvlBbHbNHnG3WYeBA=;
 b=wPppcJyjHuTuyWIdWthGZtoj0FAzotfKV1LBfmJbj+8wJRqzSg5SqkWFfVngtxY1l/ywy4hSl
 Kr2LUJJUa/EBs9SBUCOU7vXkEyZ3h/6QmJK4ovOydDyJbX81ffIWvGf
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit a829dd5b3840 ("ALSA: usx2y: Coding style fixes") split the
prepare and submit check in usx2y_usbpcm_usbframe_complete() into two
checks. Both checks prepare the playback URB, so the URB is never
submitted. In the hwdep PCM mode, playback then never starts. The
playback prepare waits until a URB error stops the streams, for example
on unplug.

Submit the URB after preparing it, as the code did before that commit.

Noticed during an LLM-assisted review of
usx2y_usbpcm_usbframe_complete(). Reproduced in a userspace harness.
Not tested on hardware.

Fixes: a829dd5b3840 ("ALSA: usx2y: Coding style fixes")
Cc: stable@vger.kernel.org
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 sound/usb/usx2y/usx2yhwdeppcm.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/sound/usb/usx2y/usx2yhwdeppcm.c b/sound/usb/usx2y/usx2yhwdeppcm.c
index d6f688377951..8bc4b5cac408 100644
--- a/sound/usb/usx2y/usx2yhwdeppcm.c
+++ b/sound/usb/usx2y/usx2yhwdeppcm.c
@@ -202,7 +202,7 @@ static int usx2y_usbpcm_usbframe_complete(struct snd_usx2y_substream *capsubs,
 		err = usx2y_hwdep_urb_play_prepare(playbacksubs, urb);
 		if (err)
 			return err;
-		err = usx2y_hwdep_urb_play_prepare(playbacksubs, urb);
+		err = usx2y_urb_submit(playbacksubs, urb, frame);
 		if (err)
 			return err;
 	}

---
base-commit: e6dbeaf573d11043052c0ea0dbfeb47885263aef
change-id: 20261214-usx2y-hwdep-play-submit-2a6d27dae4d1

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

