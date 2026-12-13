From: Troels Vognbjerg <hekatombe@gmail.com>
Date: Sun, 13 Dec 2026 23:10:38 +0100
Subject: [PATCH] soc: qcom: smem_dramc: Fix DRAM frequency overflow on
 Glymur
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-b4-v1-1-6eb495c55a3f@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0Nj3SQTXXPjlETjRKNEM/M0MyWgwoKi1LTMCrAh0bEQfnFpUlZqcgl
 Ip1JtLQCn5cjwZgAAAA==
X-Change-ID: 20261213-b4-73da3a2a67f6
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, Troels Vognbjerg <hekatombe@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1039; i=hekatombe@gmail.com;
 h=from:subject:message-id; bh=JSQnEhHFOLrW1p277JHoSYxGxCeu6dWC+yne3YjNjgI=;
 b=owGbwMvMwCVmo5KxuyxHyZ/xtFoSQ7a8+IPEnUW75qR372f7t20ie1CH+YT1iiUlfVysR8uOe
 KbYxMh1TGRhEONisBRTZDkVo2s5h+X92bdKsV9h5rAygQyRFmlgAAIWBr7cxLxSIx0jPVNtQz1D
 Ix1jHSMGLk4BmOrXVowMb67d+vLg+//5OVv+PMgt2dfeNPnIS7tOi5Q7Iee7FLinhzAybLnheXG
 SuU3Cpu5KdhnNjTpycw6ssu6IZOGKuGft89eKFQA=
X-Developer-Key: i=hekatombe@gmail.com; a=openpgp;
 fpr=CA5C2D399C04EFCDED225DF53C2468BB766C224F
X-Endpoint-Received: by B4 Relay for hekatombe@gmail.com/default with auth_id=1865
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Use 1000UL when converting kHz to Hz to avoid 32-bit overflow
for DRAM frequencies above 4294967 kHz.

Fixes: 713f6b15f361 ("soc: qcom: smem: support Glymur DRAM info")
Signed-off-by: Troels Vognbjerg <hekatombe@gmail.com>
---
 drivers/soc/qcom/smem_dramc.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/soc/qcom/smem_dramc.c b/drivers/soc/qcom/smem_dramc.c
index a1964faf2341..4e37a3532ed9 100644
--- a/drivers/soc/qcom/smem_dramc.c
+++ b/drivers/soc/qcom/smem_dramc.c
@@ -344,7 +344,7 @@ static void smem_dram_parse_v7_glymur_data(struct smem_dram *dram, void *data)
 		if (freq_entry->freq_khz && freq_entry->enabled) {
 			u32 freq_khz = le32_to_cpu(freq_entry->freq_khz);
 
-			dram->frequencies[dram->num_frequencies++] = 1000 * freq_khz;
+			dram->frequencies[dram->num_frequencies++] = 1000UL * freq_khz;
 		}
 	}
 }

---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-b4-73da3a2a67f6

Best regards,
--  
Troels Vognbjerg <hekatombe@gmail.com>

