From: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
Date: Sun, 06 Dec 2026 19:49:14 +0100
Subject: [PATCH] drm/msm/a6xx: Fix unused upper rail bits in GMU
 dep_arc_votes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-a6xx-gmu-dep-arc-votes-v1-1-6613b5f90478@gmail.com>
X-B4-Tracking: v=1; b=H4sIACmuFWsC/yXMQQ6CMBBG4auQWTtJqaYLr2JcDO0PjolAOkCaE
 O5uxeW3eG8nQ1YY3ZudMjY1ncaK9tJQfMk4gDVVk3c+tN4FllAKD5+VE2aWHHmbFhjLzV0TQhK
 4jmo8Z/RazvHj+bet3Rtx+d3oOL4FP6KtegAAAA==
X-Change-ID: 20261206-a6xx-gmu-dep-arc-votes-a403de6dae0b
To: Rob Clark <robin.clark@oss.qualcomm.com>, Sean Paul <sean@poorly.run>, 
 Konrad Dybcio <konradybcio@kernel.org>, 
 Akhil P Oommen <akhilpo@oss.qualcomm.com>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Abhinav Kumar <abhinav.kumar@linux.dev>, 
 Jessica Zhang <jesszhan0024@gmail.com>, 
 Marijn Suijten <marijn.suijten@somainline.org>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: linux-arm-msm@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 freedreno@lists.freedesktop.org, 
 Lorenzo Golluscio <gollusciolorenzo@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796582973; l=1717;
 i=gollusciolorenzo@gmail.com; s=default; h=from:subject:message-id;
 bh=9ijhvkaaMJRYWPZFMMdZehB9Ts6GxFobezzbB9W0Yto=;
 b=ZgCE4LBc8xizg+3c02XMUWn6vkicJXB3h16gmKPNDrLIX/hIYai2gq0Cn8YgFtbCACojnrDiI
 ZSmYc1aYM6/C7KgV8EK/IlOFDSHjusxYmGB39BgxnbC8ylexJGEn9Hr
X-Developer-Key: i=gollusciolorenzo@gmail.com; a=ed25519;
 pk=vjvEHm9EM/iCs/65F4jmg3XrFaZZvYGvZQRkjy5izFE=
X-Endpoint-Received: by B4 Relay for gollusciolorenzo@gmail.com/default with auth_id=1767
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In a6xx_gmu_rpmh_dep_votes_init(), unused upper rail fields above the MX
index are populated with (0x3fff << 14), which sets bits [27:14] and leaves
bits [31:28] zero (0x0fffc000 instead of 0xffffc000). The top 6-bit rail
slot in bits [31:26] therefore encodes 0x03 instead of the unused sentinel
0x3f.

Use GENMASK(31, 14) so all unused dependency rail slots above the MX index
encode 0x3f. Targets with a BX rail continue to overwrite bits [25:20] via
FIELD_MODIFY(GMU_BX_MASK, ...).

Fixes: 06cfbca0e1c6 ("drm/msm/a6xx: Share dependency vote table with GMU")
Signed-off-by: Lorenzo Golluscio <gollusciolorenzo@gmail.com>
---
Verified on Qualcomm SM8750 (OnePlus Pad 3, Adreno 830v1 / GMU v5.1.25)
against stock SM8750 KGSL vote encoding; HFI perf-table ACK err=0.

Tooling note: patch formatting, upstream linux-next verification, and
changelog drafting were assisted by Antigravity (Gemini 4 Neon).
---
 drivers/gpu/drm/msm/adreno/a6xx_gmu.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/msm/adreno/a6xx_gmu.c b/drivers/gpu/drm/msm/adreno/a6xx_gmu.c
index b595da86f..d49cf9fd7 100644
--- a/drivers/gpu/drm/msm/adreno/a6xx_gmu.c
+++ b/drivers/gpu/drm/msm/adreno/a6xx_gmu.c
@@ -1868,7 +1868,7 @@ static int a6xx_gmu_rpmh_dep_votes_init(struct device *dev, u32 *votes,
 			return index;
 
 		/* Construct the vote */
-		votes[i] = (0x3fff << 14) | (index << 8) | (0xff);
+		votes[i] = GENMASK(31, 14) | (index << 8) | 0xff;
 
 		if (!gbx)
 			continue;

---
base-commit: 29beb21c21ada7207692b2d69fc58dcd15dab6e9
change-id: 20261206-a6xx-gmu-dep-arc-votes-a403de6dae0b

Best regards,
--  
Lorenzo Golluscio <gollusciolorenzo@gmail.com>

