From: Joonho Lee <mynameisjune111@gmail.com>
Date: Mon, 21 Dec 2026 10:13:34 +0900
Subject: [PATCH v36 13/16] ALSA: virtio: keep control timeouts finite
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-fix-virtio-snd-recovery-final-v36-13-7d78a4654466@gmail.com>
References: <20261221-fix-virtio-snd-recovery-final-v36-0-7d78a4654466@gmail.com>
In-Reply-To: <20261221-fix-virtio-snd-recovery-final-v36-0-7d78a4654466@gmail.com>
To: Takashi Iwai <tiwai@suse.com>
Cc: corbet@lwn.net, skhan@linuxfoundation.org, rdunlap@infradead.org, 
 perex@perex.cz, mst@redhat.com, jasowangio@gmail.com, eperezma@redhat.com, 
 xuanzhuo@linux.alibaba.com, anton.yakovlev@opensynergy.com, 
 linux-doc@vger.kernel.org, linux-sound@vger.kernel.org, 
 virtualization@lists.linux.dev, Joonho Lee <mynameisjune111@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797815610; l=2484;
 i=mynameisjune111@gmail.com; s=default; h=from:subject:message-id;
 bh=y2nxsSlkyplpnLWqnUGBNieYdhiID3JlQcKHEe6RoA0=;
 b=4rEFs6x/eGuDkqJNGi9wOE+kSTKhwE3ZwOLFedrKdNrXzTH+rDlQquB+OWwPM2/Xwpk5G3hIB
 BE3BJIYjE9iCqwi00uLUiYGz8BQC6EVrG1FFqynvD9d3zM6PcRP9etF
X-Developer-Key: i=mynameisjune111@gmail.com; a=ed25519;
 pk=wqkZdvfcC8g8fDi6f0Y58LlaXIo+ubf6Y/9Lr9yhshc=
X-Endpoint-Received: by B4 Relay for mynameisjune111@gmail.com/default with auth_id=1508
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Clamp the millisecond input before conversion and cap the result at
MAX_JIFFY_OFFSET. This keeps a large module parameter below
MAX_SCHEDULE_TIMEOUT on 32-bit systems with HZ=1000.

OpenAI Codex assisted with the implementation and commit message.

Fixes: 9d45e514da88 ("ALSA: virtio: handling control messages")
Signed-off-by: Joonho Lee <mynameisjune111@gmail.com>
---
 sound/virtio/virtio_card.h    | 14 ++++++++++++++
 sound/virtio/virtio_ctl_msg.c |  4 ++--
 2 files changed, 16 insertions(+), 2 deletions(-)

diff --git a/sound/virtio/virtio_card.h b/sound/virtio/virtio_card.h
index a733fa684c863bff4b1ae5a74fdeb5a6f49a11f0..b88f17e33cd3ae7ae3769c437c326d14c0241140 100644
--- a/sound/virtio/virtio_card.h
+++ b/sound/virtio/virtio_card.h
@@ -86,6 +86,20 @@ struct virtio_snd {
 /* Message completion timeout in milliseconds (module parameter). */
 extern u32 virtsnd_msg_timeout_ms;
 
+/* msecs_to_jiffies() interprets values above INT_MAX as infinite. */
+static inline unsigned long virtsnd_timeout_jiffies(u64 ms)
+{
+	unsigned long ticks = msecs_to_jiffies(clamp_t(u64, ms, 1, INT_MAX));
+
+	return min_t(unsigned long, ticks, MAX_JIFFY_OFFSET);
+}
+
+static inline unsigned long virtsnd_control_timeout(void)
+{
+	return virtsnd_timeout_jiffies(READ_ONCE(virtsnd_msg_timeout_ms));
+}
+
+
 static inline struct virtio_snd_queue *
 virtsnd_control_queue(struct virtio_snd *snd)
 {
diff --git a/sound/virtio/virtio_ctl_msg.c b/sound/virtio/virtio_ctl_msg.c
index 07df43f923f55f7c371827e00aec44dac6db65de..6a1d036ee556cd6d7e7a6bd91b0a70ef3e676cb8 100644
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

