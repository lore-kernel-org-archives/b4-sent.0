From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Tue, 01 Dec 2026 07:28:10 +0000
Subject: [PATCH] media: verisilicon: av1: Fix the reference scale register
 order
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-av1-ref-scale-v1-1-f0a1002cd279@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIwND3cQyQ92i1DTd4uTEnFRd4xQjE4M0A8Mks5QkJaCeAqBUZgXYvOh
 YCL+4NCkrNbkEZIhSbS0A1dTkiHEAAAA=
X-Change-ID: 20261201-av1-ref-scale-3d240f01b6db
To: Nicolas Dufresne <nicolas.dufresne@collabora.com>, 
 Benjamin Gaignard <benjamin.gaignard@collabora.com>, 
 Philipp Zabel <p.zabel@pengutronix.de>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Heiko Stuebner <heiko@sntech.de>, Hans Verkuil <hverkuil@kernel.org>
Cc: linux-media@vger.kernel.org, linux-rockchip@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796110090; l=4067;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=gYH37YK4hmZ7dxPt0CGlqkYLijUdBBmEV9HQxU5vQdQ=;
 b=X8k8I7K221gjLFwyxZlO3KSXCVihLeA3aVs2xyaSShHc5FvNEyJ0l/K4uzjI/PYIvdH2LdYM6
 Si2s4CdcAMgBz3Rmt39vIoppigeJuxv6bt+z4WTQxpLpRB4ROQEbXM3
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The horizontal scale field is bits 16-31 and the vertical one bits 0-15.
The driver wrote the width ratio into the vertical field and the height
ratio into the horizontal one, so references whose width and height
ratios differ were scaled with the wrong factors.

Fixes: 727a400686a2 ("media: verisilicon: Add Rockchip AV1 decoder")
Cc: stable@vger.kernel.org
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
Tested on RK3588 with five libaom streams whose references scale
differently in x and y: bit-exact with libdav1d, wrong before.

Developed with Claude (Anthropic), which wrote the code and the commit
message. I reviewed every change.
---
 .../verisilicon/rockchip_vpu981_hw_av1_dec.c       | 28 +++++++++++-----------
 1 file changed, 14 insertions(+), 14 deletions(-)

diff --git a/drivers/media/platform/verisilicon/rockchip_vpu981_hw_av1_dec.c b/drivers/media/platform/verisilicon/rockchip_vpu981_hw_av1_dec.c
index f143df99cdb5..3dcbd8095938 100644
--- a/drivers/media/platform/verisilicon/rockchip_vpu981_hw_av1_dec.c
+++ b/drivers/media/platform/verisilicon/rockchip_vpu981_hw_av1_dec.c
@@ -86,44 +86,44 @@ rockchip_vpu981_av1_dec_set_ref(struct hantro_ctx *ctx, int ref, int idx,
 	case 0:
 		hantro_reg_write(vpu, &av1_ref0_height, height);
 		hantro_reg_write(vpu, &av1_ref0_width, width);
-		hantro_reg_write(vpu, &av1_ref0_ver_scale, scale_width);
-		hantro_reg_write(vpu, &av1_ref0_hor_scale, scale_height);
+		hantro_reg_write(vpu, &av1_ref0_hor_scale, scale_width);
+		hantro_reg_write(vpu, &av1_ref0_ver_scale, scale_height);
 		break;
 	case 1:
 		hantro_reg_write(vpu, &av1_ref1_height, height);
 		hantro_reg_write(vpu, &av1_ref1_width, width);
-		hantro_reg_write(vpu, &av1_ref1_ver_scale, scale_width);
-		hantro_reg_write(vpu, &av1_ref1_hor_scale, scale_height);
+		hantro_reg_write(vpu, &av1_ref1_hor_scale, scale_width);
+		hantro_reg_write(vpu, &av1_ref1_ver_scale, scale_height);
 		break;
 	case 2:
 		hantro_reg_write(vpu, &av1_ref2_height, height);
 		hantro_reg_write(vpu, &av1_ref2_width, width);
-		hantro_reg_write(vpu, &av1_ref2_ver_scale, scale_width);
-		hantro_reg_write(vpu, &av1_ref2_hor_scale, scale_height);
+		hantro_reg_write(vpu, &av1_ref2_hor_scale, scale_width);
+		hantro_reg_write(vpu, &av1_ref2_ver_scale, scale_height);
 		break;
 	case 3:
 		hantro_reg_write(vpu, &av1_ref3_height, height);
 		hantro_reg_write(vpu, &av1_ref3_width, width);
-		hantro_reg_write(vpu, &av1_ref3_ver_scale, scale_width);
-		hantro_reg_write(vpu, &av1_ref3_hor_scale, scale_height);
+		hantro_reg_write(vpu, &av1_ref3_hor_scale, scale_width);
+		hantro_reg_write(vpu, &av1_ref3_ver_scale, scale_height);
 		break;
 	case 4:
 		hantro_reg_write(vpu, &av1_ref4_height, height);
 		hantro_reg_write(vpu, &av1_ref4_width, width);
-		hantro_reg_write(vpu, &av1_ref4_ver_scale, scale_width);
-		hantro_reg_write(vpu, &av1_ref4_hor_scale, scale_height);
+		hantro_reg_write(vpu, &av1_ref4_hor_scale, scale_width);
+		hantro_reg_write(vpu, &av1_ref4_ver_scale, scale_height);
 		break;
 	case 5:
 		hantro_reg_write(vpu, &av1_ref5_height, height);
 		hantro_reg_write(vpu, &av1_ref5_width, width);
-		hantro_reg_write(vpu, &av1_ref5_ver_scale, scale_width);
-		hantro_reg_write(vpu, &av1_ref5_hor_scale, scale_height);
+		hantro_reg_write(vpu, &av1_ref5_hor_scale, scale_width);
+		hantro_reg_write(vpu, &av1_ref5_ver_scale, scale_height);
 		break;
 	case 6:
 		hantro_reg_write(vpu, &av1_ref6_height, height);
 		hantro_reg_write(vpu, &av1_ref6_width, width);
-		hantro_reg_write(vpu, &av1_ref6_ver_scale, scale_width);
-		hantro_reg_write(vpu, &av1_ref6_hor_scale, scale_height);
+		hantro_reg_write(vpu, &av1_ref6_hor_scale, scale_width);
+		hantro_reg_write(vpu, &av1_ref6_ver_scale, scale_height);
 		break;
 	default:
 		pr_warn("AV1 invalid reference frame index\n");

---
base-commit: 95c189b26efb07257888ccf9d873a5c366aafbc6
change-id: 20261201-av1-ref-scale-3d240f01b6db

Best regards,
--  
Arun Iyengar <aiyengar1990@gmail.com>

