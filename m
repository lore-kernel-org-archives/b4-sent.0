From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Tue, 08 Dec 2026 20:43:58 +0800
Subject: [PATCH 1/3] media: chips-media: wave5: Check the encoder frame
 buffer count
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-wave5-fw-values-v1-1-95e26d68152b@gmail.com>
References: <20261208-wave5-fw-values-v1-0-95e26d68152b@gmail.com>
In-Reply-To: <20261208-wave5-fw-values-v1-0-95e26d68152b@gmail.com>
To: Nas Chung <nas.chung@chipsnmedia.com>, 
 Jackson Lee <jackson.lee@chipsnmedia.com>
Cc: Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Maoyi Xie <maoyixie.tju@gmail.com>, 
 Nicolas Dufresne <nicolas.dufresne@collabora.com>, 
 linux-media@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796733837; l=1797;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=QksC1Iziy3+MK2RqSU8S9+tVVKgOTPTpOqFiwL/fvfY=;
 b=9GHgQNaQqplqyunMPbOAT3a+1yLmCxRCU32oj6Yo0kRJ89m0h+CTvxv2jDDXyjO85RSOkwBml
 F+Bs3Q0At77DYSjqEXlTlZ0spks2Qjbs2pEWL4vzdVkrgkLlk13W9V7
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

initialize_sequence() takes the frame buffer count from the
W5_RET_ENC_NUM_REQUIRED_FB register without a check. prepare_fb() fills
that many entries of inst->frame_vbuf and inst->frame_buf, which have
MAX_REG_FRAME entries each. The field after frame_vbuf is fbc_buf_count
itself. With a larger count the loop overwrites its own limit and
can write past the end of the instance.

Reject a count above MAX_REG_FRAME.

Found with a CodeQL-based static analysis tool. Reproduced in a
userspace harness under AddressSanitizer. Not tested on hardware.

Fixes: 9707a6254a8a ("media: chips-media: wave5: Add the v4l2 layer")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/media/platform/chips-media/wave5/wave5-vpu-enc.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/drivers/media/platform/chips-media/wave5/wave5-vpu-enc.c b/drivers/media/platform/chips-media/wave5/wave5-vpu-enc.c
index f9fcdf4c224b..87e2d33d6064 100644
--- a/drivers/media/platform/chips-media/wave5/wave5-vpu-enc.c
+++ b/drivers/media/platform/chips-media/wave5/wave5-vpu-enc.c
@@ -1288,6 +1288,12 @@ static int initialize_sequence(struct vpu_instance *inst)
 	if (ret)
 		return ret;
 
+	if (initial_info.min_frame_buffer_count > MAX_REG_FRAME) {
+		dev_err(inst->dev->dev, "%s: invalid frame buffer count: %u\n",
+			__func__, initial_info.min_frame_buffer_count);
+		return -EINVAL;
+	}
+
 	dev_dbg(inst->dev->dev, "%s: min_frame_buffer: %u | min_source_buffer: %u\n",
 		__func__, initial_info.min_frame_buffer_count,
 		initial_info.min_src_frame_count);

-- 
2.34.1

