From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Tue, 08 Dec 2026 20:44:00 +0800
Subject: [PATCH 3/3] media: chips-media: wave5: Check the decoder frame
 buffer count
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-wave5-fw-values-v1-3-95e26d68152b@gmail.com>
References: <20261208-wave5-fw-values-v1-0-95e26d68152b@gmail.com>
In-Reply-To: <20261208-wave5-fw-values-v1-0-95e26d68152b@gmail.com>
To: Nas Chung <nas.chung@chipsnmedia.com>, 
 Jackson Lee <jackson.lee@chipsnmedia.com>
Cc: Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Maoyi Xie <maoyixie.tju@gmail.com>, 
 Nicolas Dufresne <nicolas.dufresne@collabora.com>, 
 linux-media@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796733837; l=1900;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=JIQmCTbZq/j06D4ds/3ho9KoMB+/EEfJgTTqXkpcEjU=;
 b=zmId7nVNWyJMkIbXiGJvyjNGJT37pR/bD5HCBfvJDfTF2IJnh32dj0inPttS/sfxirhaDG2Is
 hmqUfflpwjyBlsKrJ9c1hkTVBjIKtcsw6D1ZSezWwslV6TNEy1+UJho
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

wave5_prepare_fb() fills fbc_buf_count entries of inst->frame_buf and
then one per ready capture buffer. It checks both counts against
WAVE5_MAX_FBS only after that. fbc_buf_count is the firmware value
W5_RET_DEC_NUM_REQUIRED_FB plus one. With a value of 32 and 32 capture
buffers queued, the second loop writes frame_buf[64], one entry past
the array. That entry overlaps frame_vbuf[0..2], whose buffers are
later freed with wrong addresses.

Check both counts before the loops.

Noticed during an LLM-assisted review. Reproduced in a userspace
harness under AddressSanitizer. Not tested on hardware.

Fixes: 9707a6254a8a ("media: chips-media: wave5: Add the v4l2 layer")
Cc: stable@vger.kernel.org
Reported-by: Sashiko <sashiko-bot@kernel.org>
Closes: https://lore.kernel.org/all/20260604021903.328321F00893@smtp.kernel.org/
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/media/platform/chips-media/wave5/wave5-vpu-dec.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/media/platform/chips-media/wave5/wave5-vpu-dec.c b/drivers/media/platform/chips-media/wave5/wave5-vpu-dec.c
index 86bc36ee17fd..c915277c3489 100644
--- a/drivers/media/platform/chips-media/wave5/wave5-vpu-dec.c
+++ b/drivers/media/platform/chips-media/wave5/wave5-vpu-dec.c
@@ -1027,6 +1027,9 @@ static int wave5_prepare_fb(struct vpu_instance *inst)
 	linear_num = v4l2_m2m_num_dst_bufs_ready(m2m_ctx);
 	non_linear_num = inst->fbc_buf_count;
 
+	if (non_linear_num >= WAVE5_MAX_FBS || linear_num >= WAVE5_MAX_FBS)
+		return -EINVAL;
+
 	for (i = 0; i < non_linear_num; i++) {
 		struct frame_buffer *frame = &inst->frame_buf[i];
 		struct vpu_buf *vframe = &inst->frame_vbuf[i];

-- 
2.34.1

