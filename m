From: Joonho Lee <mynameisjune111@gmail.com>
Date: Mon, 21 Dec 2026 10:13:37 +0900
Subject: [PATCH v36 16/16] docs: describe virtio-sound capture and reset
 policies
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-fix-virtio-snd-recovery-final-v36-16-7d78a4654466@gmail.com>
References: <20261221-fix-virtio-snd-recovery-final-v36-0-7d78a4654466@gmail.com>
In-Reply-To: <20261221-fix-virtio-snd-recovery-final-v36-0-7d78a4654466@gmail.com>
To: Takashi Iwai <tiwai@suse.com>
Cc: corbet@lwn.net, skhan@linuxfoundation.org, rdunlap@infradead.org, 
 perex@perex.cz, mst@redhat.com, jasowangio@gmail.com, eperezma@redhat.com, 
 xuanzhuo@linux.alibaba.com, anton.yakovlev@opensynergy.com, 
 linux-doc@vger.kernel.org, linux-sound@vger.kernel.org, 
 virtualization@lists.linux.dev, Joonho Lee <mynameisjune111@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797815610; l=4695;
 i=mynameisjune111@gmail.com; s=default; h=from:subject:message-id;
 bh=IXe/UHN4k0eN9s7AleIY9Srwd2+B4ijWo05StaYQBbA=;
 b=BqDaI37bnuJeXAQht+RO7PdKmF87ILNE32sMG38+m1PkifRC9xeBTtH464R1sIu450OKwPZoN
 qyMUr2HNodBA9zKtXq3PiN48C0PTecAJPvinlC1qCcVYiFcqWIFkXUa
X-Developer-Key: i=mynameisjune111@gmail.com; a=ed25519;
 pk=wqkZdvfcC8g8fDi6f0Y58LlaXIo+ubf6Y/9Lr9yhshc=
X-Endpoint-Received: by B4 Relay for mynameisjune111@gmail.com/default with auth_id=1508
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Document capture buffer ownership, short response layout, automatic
pause policy selection and the consequences of late control replies.
Explain when playback RESET can return EBUSY.

OpenAI Codex assisted with the implementation and commit message.

Signed-off-by: Joonho Lee <mynameisjune111@gmail.com>
---
 Documentation/admin-guide/kernel-parameters.txt | 14 ++++++++
 Documentation/sound/alsa-configuration.rst      | 48 +++++++++++++++++++++++++
 2 files changed, 62 insertions(+)

diff --git a/Documentation/admin-guide/kernel-parameters.txt b/Documentation/admin-guide/kernel-parameters.txt
index 62868c746143922267e4a89494f928694a3798bc..185fafbefb085246dc3adc63761fa68cc855b125 100644
--- a/Documentation/admin-guide/kernel-parameters.txt
+++ b/Documentation/admin-guide/kernel-parameters.txt
@@ -8370,6 +8370,20 @@ Kernel parameters
 
 			Can be used multiple times for multiple devices.
 
+	virtio_snd.capture_packed_status= [HW,ALSA]
+			Read an explicitly enabled packed status trailer after
+			the returned capture data. The fixed status scatterlist is
+			used by default.
+			Format: <bool>
+			Default: false.
+
+	virtio_snd.capture_pause_restart= [HW,ALSA]
+			Use RELEASE on pause and PREPARE on resume when enabled.
+			Otherwise retain the prepared stream across STOP and START.
+			Format: <bool>
+			Default: enabled on Apple Virtualization.framework guests
+			and disabled elsewhere. Omit for automatic detection.
+
 	vga=		[BOOT,X86-32] Select a particular video mode
 			See Documentation/arch/x86/boot.rst and
 			Documentation/admin-guide/svga.rst.
diff --git a/Documentation/sound/alsa-configuration.rst b/Documentation/sound/alsa-configuration.rst
index 6a0af5423e4096ef51c786c384c1d94849b3ffa7..2d5146b0e712ba1e39550ced437687c7ac1348af 100644
--- a/Documentation/sound/alsa-configuration.rst
+++ b/Documentation/sound/alsa-configuration.rst
@@ -2537,6 +2537,54 @@ midi_devs
 
 This module supports multiple cards.
 
+Module virtio-snd
+-----------------
+
+Virtio-sound capture receives data into a separate request buffer for each
+PCM period. The driver validates the responses and appends frame-aligned audio
+to the ALSA ring in request order. Valid short responses are retained. Empty
+responses are accepted only during bounded startup or for requests already in
+flight at STOP or PAUSE.
+
+capture_packed_status
+    Enable this for backends that place the status immediately after the
+    returned audio in a partially filled capture request. The default
+    expects status in the final scatterlist entry. The layouts coincide
+    for full requests. A mismatch may only become visible when a backend
+    returns a short buffer during PAUSE or STOP. Select this independently
+    of the virtqueue ring format and the pause policy.
+    (default = false)
+
+capture_pause_restart
+    By default (-1), Apple Virtualization.framework guests release capture
+    on pause and issue PREPARE before restarting. Other guests retain the
+    prepared stream across STOP and START. Set 1 to force release and
+    reprepare or 0 to force STOP and START. The parameter reports the
+    configured policy. Omit it to select automatic detection.
+
+Each capture request uses separately allocated pages for its payload.
+The last page may be only partially used. Allocator rounding can make total
+additional memory exceed the ALSA ring size, especially with small periods.
+The request buffers remain
+allocated from hw_params until hw_free.
+Captured audio is copied from each request buffer into the ALSA ring.
+
+Playback RESET can return EBUSY while the device still owns submitted
+periods. Stop playback and wait for those requests to return before retrying.
+A linked RESET does not undo a reset already completed on an earlier member.
+
+A PCM control request that is not answered within ``msg_timeout_ms`` remains
+owned by the device. The driver sends no further PCM control request for that
+stream until the reply arrives. Trigger operations fail meanwhile. A timed-out
+request gets one additional wait window of four ``msg_timeout_ms`` intervals.
+The hw_params and prepare callbacks share the remaining time in this window.
+Open reports EBUSY while the reply is pending within the window and EIO after
+expiry. Teardown leaves unresolved requests to the transport. After a late
+reply, operations continue from the device state it reports.
+
+If the reply never arrives, the stream remains unavailable until the driver
+is rebound. The driver does not automatically reset the device.
+
 Module snd-virtuoso
 -------------------
 

-- 
Git-157)

