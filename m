From: Edward Jessen <edwardjessen@gmail.com>
Date: Fri, 01 Jan 2027 20:55:31 -0600
Subject: [PATCH] drm/msm/a5xx: Program UCHE highest_bank_bit on Adreno 508
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-a508-uche-hbb-v1-1-2811a0a50254@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqEMAxA0atI1hNoI1XxKjKLtkYbFyqtiiDe3
 Y6zfIv/L0gchRO0xQWRD0myzBn6U4APdh4Zpc8GUlQrrTRaoxrcfWAMzqFpqCdb0mCogtyskQc
 531/3/TvtbmK//SZw3w9A25IQcQAAAA==
X-Change-ID: 20270101-a508-uche-hbb-582d2a32f526
To: Rob Clark <robin.clark@oss.qualcomm.com>, Sean Paul <sean@poorly.run>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Akhil P Oommen <akhilpo@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jordan Crouse <jordan@cosmicpenguin.net>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@somainline.org>
Cc: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 freedreno@lists.freedesktop.org, Edward Jessen <edwardjessen@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798858530; l=2259;
 i=edwardjessen@gmail.com; h=from:subject:message-id;
 bh=cW/YgKpQLi0qN+snI/I/9nrR1qD6ErpbqRxOEEkCXpA=;
 b=BjmByRFArLZ3CLxBiTlDrPmYRX+gZV5ks8QCQ8wOmansk+uHo39NQuTUaNkh+RclkVaWRuGMJ
 Qj9lo2zNy/yBgJPw9F0pBJrN3yWm6VqE7QEKfHgdU8IlBroQ8rJUMLR
X-Developer-Key: i=edwardjessen@gmail.com; a=ed25519;
 pk=i/CaLjB/3M5LmIrYjEEcl4NadtmQXb5CS2fgn8A5PkQ=
X-Endpoint-Received: by B4 Relay for edwardjessen@gmail.com/default with auth_id=2081
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On Qualcomm SDM630 (Adreno 508 / A508), ubwc_config reports
highest_bank_bit = 14 (hbb = 1), which a5xx_hw_init() writes into
REG_A5XX_TPL1_MODE_CNTL and REG_A5XX_RB_MODE_CNTL.

However, Adreno 508 was omitted from the condition programming
REG_A5XX_UCHE_DBG_ECO_CNTL_2 (which listed only A509, A512, and A540),
leaving UCHE's bank-bit configuration mismatched against TPL1 and RB.
With Mesa Freedreno's TILE5_3 hardware texture macrotiling enabled, this
bank-swizzle mismatch corrupts 2D tiled textures (such as Wayland/Phosh
launcher icons).

Include adreno_is_a508() alongside A509, A512, and A540 when writing
REG_A5XX_UCHE_DBG_ECO_CNTL_2 so hardware macrotiling renders cleanly on
SDM630 / Adreno 508.

Fixes: 1d832ab30ce6 ("drm/msm/a5xx: Add support for Adreno 508, 509, 512 GPUs")
Signed-off-by: Edward Jessen <edwardjessen@gmail.com>
---
Tested on Motorola Moto X4 (XT1900-1, SDM630 / Adreno 508) with Mesa
Freedreno TILE5_3 hardware macrotiling enabled: eliminates 2D tiled
texture corruption in Wayland/Phosh.

Tool-Generated Content Disclosure: Patch analysis and commit message
drafted with assistance from Google Antigravity and reviewed,
hardware-tested, and signed off by Edward Jessen.
---
 drivers/gpu/drm/msm/adreno/a5xx_gpu.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/gpu/drm/msm/adreno/a5xx_gpu.c b/drivers/gpu/drm/msm/adreno/a5xx_gpu.c
index 4af6501ef463..ae22d46171ad 100644
--- a/drivers/gpu/drm/msm/adreno/a5xx_gpu.c
+++ b/drivers/gpu/drm/msm/adreno/a5xx_gpu.c
@@ -840,8 +840,8 @@ static int a5xx_hw_init(struct msm_gpu *gpu)
 	gpu_write(gpu, REG_A5XX_TPL1_MODE_CNTL, hbb << 7);
 	gpu_write(gpu, REG_A5XX_RB_MODE_CNTL, hbb << 1);
 
-	if (adreno_is_a509(adreno_gpu) || adreno_is_a512(adreno_gpu) ||
-	    adreno_is_a540(adreno_gpu))
+	if (adreno_is_a508(adreno_gpu) || adreno_is_a509(adreno_gpu) ||
+	    adreno_is_a512(adreno_gpu) || adreno_is_a540(adreno_gpu))
 		gpu_write(gpu, REG_A5XX_UCHE_DBG_ECO_CNTL_2, hbb);
 
 	/* Disable All flat shading optimization (ALLFLATOPTDIS) */

---
base-commit: 87b69755cfd30f028f8f8822a7f1ea88036f7d88
change-id: 20270101-a508-uche-hbb-582d2a32f526

Best regards,
--  
Edward Jessen <edwardjessen@gmail.com>

