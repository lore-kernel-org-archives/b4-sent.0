From: Joonho Lee <mynameisjune111@gmail.com>
Date: Sat, 12 Dec 2026 22:42:18 +0900
Subject: [PATCH v35 09/16] ALSA: virtio: bound control message timeouts
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-fix-virtio-snd-recovery-final-v35-9-01f61ec0cdbd@gmail.com>
References: <20261212-fix-virtio-snd-recovery-final-v35-0-01f61ec0cdbd@gmail.com>
In-Reply-To: <20261212-fix-virtio-snd-recovery-final-v35-0-01f61ec0cdbd@gmail.com>
To: linux-sound@vger.kernel.org, 
 Anton Yakovlev <anton.yakovlev@opensynergy.com>, 
 Matias Ezequiel Vara Larsen <mvaralar@redhat.com>
Cc: tiwai@suse.com, perex@perex.cz, mst@redhat.com, 
 virtualization@lists.linux.dev, linux-kernel@vger.kernel.org, 
 corbet@lwn.net, skhan@linuxfoundation.org, rdunlap@infradead.org, 
 linux-doc@vger.kernel.org, Takashi Iwai <tiwai@suse.de>, 
 Joonho Lee <mynameisjune111@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797082948; l=2192;
 i=mynameisjune111@gmail.com; s=default; h=from:subject:message-id;
 bh=pe4uAKQQ5J8lxL72z+DUh2zjt8/KV0WD0GTI1cpfeBM=;
 b=EEQv/Ph/6IZiINfd9A9gb0FWWSvhbBYqRv6lzNxMpfptk8NO32IEhp4BKl/SBCxRINvPfEO87
 pVKmbxFh+W9AT5qQO5O9eZ6bB/LeCT6W9gLUBZTXgjwsR6bPmIvR8cb
X-Developer-Key: i=mynameisjune111@gmail.com; a=ed25519;
 pk=wqkZdvfcC8g8fDi6f0Y58LlaXIo+ubf6Y/9Lr9yhshc=
X-Endpoint-Received: by B4 Relay for mynameisjune111@gmail.com/default with auth_id=1508
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Clamp msg_timeout_ms before passing it to msecs_to_jiffies(), where values
above INT_MAX can become an infinite wait. Store the timeout and
wait result in the types returned by the kernel APIs.

Control waits retain their existing signal behavior at this stage.

Fixes: 9d45e514da88 ("ALSA: virtio: handling control messages")
Signed-off-by: Joonho Lee <mynameisjune111@gmail.com>
---
 sound/virtio/virtio_card.h    | 8 ++++++++
 sound/virtio/virtio_ctl_msg.c | 4 ++--
 2 files changed, 10 insertions(+), 2 deletions(-)

diff --git a/sound/virtio/virtio_card.h b/sound/virtio/virtio_card.h
index a733fa684..a91dbb926 100644
--- a/sound/virtio/virtio_card.h
+++ b/sound/virtio/virtio_card.h
@@ -86,6 +86,14 @@ struct virtio_snd {
 /* Message completion timeout in milliseconds (module parameter). */
 extern u32 virtsnd_msg_timeout_ms;
 
+/* msecs_to_jiffies() interprets values above INT_MAX as infinite. */
+static inline unsigned long virtsnd_control_timeout(void)
+{
+	return msecs_to_jiffies(clamp_t(u32, READ_ONCE(virtsnd_msg_timeout_ms),
+				       1, INT_MAX));
+}
+
+
 static inline struct virtio_snd_queue *
 virtsnd_control_queue(struct virtio_snd *snd)
 {
diff --git a/sound/virtio/virtio_ctl_msg.c b/sound/virtio/virtio_ctl_msg.c
index 07df43f92..6a1d036ee 100644
--- a/sound/virtio/virtio_ctl_msg.c
+++ b/sound/virtio/virtio_ctl_msg.c
@@ -265,7 +265,7 @@ int virtsnd_ctl_msg_send(struct virtio_snd *snd, struct virtio_snd_msg *msg,
 {
 	struct virtio_device *vdev = snd->vdev;
 	struct virtio_snd_queue *queue = virtsnd_control_queue(snd);
-	unsigned int js = msecs_to_jiffies(virtsnd_msg_timeout_ms);
+	unsigned long js = virtsnd_control_timeout();
 	struct virtio_snd_hdr *request = virtsnd_ctl_msg_request(msg);
 	struct virtio_snd_hdr *response = virtsnd_ctl_msg_response(msg);
 	unsigned int nouts = 0;
@@ -273,7 +273,7 @@ int virtsnd_ctl_msg_send(struct virtio_snd *snd, struct virtio_snd_msg *msg,
 	struct scatterlist *psgs[4];
 	bool notify = false;
 	unsigned long flags;
-	int rc;
+	long rc;
 
 	virtsnd_ctl_msg_ref(msg);
 	/* This reference stays with the queue until completion or teardown. */

-- 
Git-157)

