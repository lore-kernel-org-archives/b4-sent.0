From: Anh Nguyen Hoang <anhnh.4work@gmail.com>
Date: Wed, 16 Dec 2026 14:11:10 +0700
Subject: [PATCH] media: stm32: dcmi: Clear prepared flag in buf_cleanup
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-kbug-l2557-v1-1-33002bef6db6@gmail.com>
X-B4-Tracking: v=1; b=H4sIAI05ImsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0Mz3eyk0nTdHCNTU3PdxGRjcxMTixSzFHMjJaCGgqLUtMwKsGHRsRB
 +cWlSVmpyCcgEpdpaAFXBbZ5uAAAA
X-Change-ID: 20261216-kbug-l2557-ac37448d6d72
To: Hugues Fruchet <hugues.fruchet@foss.st.com>, 
 Alain Volmat <alain.volmat@foss.st.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Maxime Coquelin <mcoquelin.stm32@gmail.com>, 
 Alexandre Torgue <alexandre.torgue@foss.st.com>, 
 linux-media@vger.kernel.org, linux-stm32@st-md-mailman.stormreply.com, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Anh Nguyen Hoang <anhnh.4work@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797405070; l=2358;
 i=anhnh.4work@gmail.com; s=20261210; h=from:subject:message-id;
 bh=4ISRHt6jzY9BvSk3Ug/PVZnGGeguMe9/tFse0STI+8Q=;
 b=CBE+AThXSLP+Q5M8j9mp12YBfsQB2pI9szT9lryC+28xHsRReNAhOv5Av3kOgkXhKhWmrD4lx
 Jye01NdfTM7DXDDRJ0GOAS82aUGl2U1uWuIR9bN4rpr1mv+irIqCVj6
X-Developer-Key: i=anhnh.4work@gmail.com; a=ed25519;
 pk=qep3A1lIz9kbrRbJzMKJBUqwrN9O7QoQUSno6aVko3g=
X-Endpoint-Received: by B4 Relay for anhnh.4work@gmail.com/20261210 with auth_id=1820
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

dcmi_buf_cleanup() frees the DMA descriptors and sg tables of a buffer
but leaves buf->prepared set. When a DMABUF buffer is queued again with
a different dmabuf, vb2 calls buf_cleanup and then buf_prepare on the
same buffer, and dcmi_buf_prepare() skips the rebuild. The freed
descriptors are then submitted, causing a use-after-free, and the
capture is still written to the address of the previous dmabuf. The
descriptors are freed a second time when the buffer is released.

Clear buf->prepared in dcmi_buf_cleanup().

Not tested on STM32 hardware. Tested under KASAN in a KVM guest with
models of the DCMI registers, the DMA engine (built on virt-dma, like
stm32-dma) and the sensor. On the unpatched kernel, queueing a buffer
with a different dmabuf gives a slab-use-after-free in
dcmi_start_capture(), then an oops in vchan_tx_submit() on the poisoned
list node or, with CONFIG_DEBUG_LIST, a list_del corruption warning and
the next frame written to the old dmabuf. On the patched kernel every
frame lands in the dmabuf that was queued and KASAN reports nothing.

Found by a static analysis tool.

Fixes: 9b6f6208f40d ("media: stm32: dcmi: only create dma descriptor once at buf_prepare")
Cc: stable@vger.kernel.org
Signed-off-by: Anh Nguyen Hoang <anhnh.4work@gmail.com>
---
This patch was drafted with AI assistance (Claude, claude-fable-5-2).

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/media/platform/st/stm32/stm32-dcmi.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/media/platform/st/stm32/stm32-dcmi.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/media/platform/st/stm32/stm32-dcmi.c b/drivers/media/platform/st/stm32/stm32-dcmi.c
index 3d774cb4907b..3e1de0a34425 100644
--- a/drivers/media/platform/st/stm32/stm32-dcmi.c
+++ b/drivers/media/platform/st/stm32/stm32-dcmi.c
@@ -647,6 +647,8 @@ static void dcmi_buf_cleanup(struct vb2_buffer *vb)
 		dev_err(dcmi->dev, "%s: Failed to free the mdma descriptor (0x%x)\n",
 			__func__, ret);
 	sg_free_table(&buf->sgt);
+
+	buf->prepared = false;
 }
 
 static void dcmi_buf_queue(struct vb2_buffer *vb)

---
base-commit: 870d766e75582759e2cb3d214a4c39aad4b031ea
change-id: 20261216-kbug-l2557-ac37448d6d72

Best regards,
--  
Anh Nguyen Hoang <anhnh.4work@gmail.com>

