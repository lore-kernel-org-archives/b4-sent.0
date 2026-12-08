From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Tue, 08 Dec 2026 20:43:59 +0800
Subject: [PATCH 2/3] media: chips-media: wave5: Check the encoder source
 index
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-wave5-fw-values-v1-2-95e26d68152b@gmail.com>
References: <20261208-wave5-fw-values-v1-0-95e26d68152b@gmail.com>
In-Reply-To: <20261208-wave5-fw-values-v1-0-95e26d68152b@gmail.com>
To: Nas Chung <nas.chung@chipsnmedia.com>, 
 Jackson Lee <jackson.lee@chipsnmedia.com>
Cc: Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Maoyi Xie <maoyixie.tju@gmail.com>, 
 Nicolas Dufresne <nicolas.dufresne@collabora.com>, 
 linux-media@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796733837; l=1651;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=lKVgLgfQxqIqgyT7w3fRuwDkLkVCdoehz3AsYxyNrLM=;
 b=K5LwIJpfbQRO5Wp/TZsRbmVkEt/Hv0mYxT23MAQNhDibgV47shWZlo/IzVXziG9+jkUHwxsYD
 CRgJcNxgH2cD8raA8660Xws1Wpr1DY3CUlFwJKDMupoL12f1s5KTM7r
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

wave5_vpu_enc_get_output_info() indexes pts_map with the value of the
W5_RET_ENC_USED_SRC_IDX register and does not check it. pts_map has 32
entries and the value is a signed 32-bit number, so the read can land
far outside the allocation. Only a dev_dbg() uses what is read.

Skip the read for an index outside the array. Report a pts of 0 when
the read is skipped.

Found with a CodeQL-based static analysis tool. Reproduced in a
userspace harness under AddressSanitizer. Not tested on hardware.

Fixes: 45d1a2b93277 ("media: chips-media: wave5: Add vpuapi layer")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/media/platform/chips-media/wave5/wave5-vpuapi.c | 5 ++++-
 1 file changed, 4 insertions(+), 1 deletion(-)

diff --git a/drivers/media/platform/chips-media/wave5/wave5-vpuapi.c b/drivers/media/platform/chips-media/wave5/wave5-vpuapi.c
index 4c1842f02c88..1d5805e78931 100644
--- a/drivers/media/platform/chips-media/wave5/wave5-vpuapi.c
+++ b/drivers/media/platform/chips-media/wave5/wave5-vpuapi.c
@@ -914,8 +914,11 @@ int wave5_vpu_enc_get_output_info(struct vpu_instance *inst, struct enc_output_i
 		goto unlock;
 	}
 
-	if (info->recon_frame_index >= 0)
+	if (info->recon_frame_index >= 0 && info->enc_src_idx >= 0 &&
+	    info->enc_src_idx < ARRAY_SIZE(p_enc_info->pts_map))
 		info->pts = p_enc_info->pts_map[info->enc_src_idx];
+	else
+		info->pts = 0;
 
 unlock:
 	mutex_unlock(&vpu_dev->hw_lock);

-- 
2.34.1

