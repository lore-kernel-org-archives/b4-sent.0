From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Tue, 01 Dec 2026 11:03:00 +0000
Subject: [PATCH v2 2/2] media: rkvdec: vdpu381: Compress the co-located
 motion vectors of HEVC
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-rkvdec-colmv-v2-2-8ba3e18eab46@gmail.com>
References: <20261201-rkvdec-colmv-v2-0-8ba3e18eab46@gmail.com>
In-Reply-To: <20261201-rkvdec-colmv-v2-0-8ba3e18eab46@gmail.com>
To: Detlev Casanova <detlev.casanova@collabora.com>, 
 Ezequiel Garcia <ezequiel@vanguardiasur.com.ar>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Heiko Stuebner <heiko@sntech.de>
Cc: linux-media@vger.kernel.org, linux-rockchip@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796122980; l=974;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=1SarRPguWP1kaTLusWt/h5KBvyHhxP9oMhVk5ut6MU8=;
 b=LN6xlUcmgdqe2vn6fuukEigk/O70HZa1RSZsmoSFfU1LwhxGbU0ZPOnQJgPR9RmXblSEmxK31
 wmu2sOe42kVCgS2SGY0hAofCu5ZPvjAbmBLRWGnAyId+zKV5j7XwlKb
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Store the co-located motion vectors of HEVC frames compressed, as the
vendor code (MPP, hal_h265d_vdpu34x.c) always does.

Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
 drivers/media/platform/rockchip/rkvdec/rkvdec-vdpu381-hevc.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/media/platform/rockchip/rkvdec/rkvdec-vdpu381-hevc.c b/drivers/media/platform/rockchip/rkvdec/rkvdec-vdpu381-hevc.c
index e1936e87f45b..f2c3138af032 100644
--- a/drivers/media/platform/rockchip/rkvdec/rkvdec-vdpu381-hevc.c
+++ b/drivers/media/platform/rockchip/rkvdec/rkvdec-vdpu381-hevc.c
@@ -404,6 +404,8 @@ static void config_registers(struct rkvdec_ctx *ctx,
 	/* Set HEVC mode */
 	regs->common.reg009_dec_mode.dec_mode = VDPU381_MODE_HEVC;
 
+	regs->common.reg012_secondary_en.colmv_compress_en = 1;
+
 	/* Set config */
 	regs->common.reg011_important_en.buf_empty_en = 1;
 	regs->common.reg011_important_en.dec_clkgate_e = 1;

-- 
2.55.0

