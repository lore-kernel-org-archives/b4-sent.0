From: Minase Ray <nemu1.2500.o.o@gmail.com>
Date: Tue, 15 Dec 2026 21:48:14 +0900
Subject: [PATCH] soc/tegra: cbb: Fix AXPROT decoding for Tegra194 cluster
 NOCs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-tegra-cbb-axprot-v1-1-2d1daf582046@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMMQ6DMAxA0asgz7XUpFBQr1IxJMaAOwByQhUJc
 XcCjG/4f4PAKhzgU2yg/Jcg85RhHgXQ6KaBUbpssE/7NtZUGHlQh+Q9urToHLF8Nd5SQ67uasj
 ZotxLupbf9nZY/Y8pnh/Y9wNq/g8jdAAAAA==
X-Change-ID: 20261215-tegra-cbb-axprot-438b2c8ca7d7
To: Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>
Cc: linux-tegra@vger.kernel.org, stable@vger.kernel.org, 
 Minase Ray <nemu1.2500.o.o@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797338893; l=1506;
 i=nemu1.2500.o.o@gmail.com; s=20261215; h=from:subject:message-id;
 bh=4V8vRgdzR7riv5cpkT7Aj3P7OSwtcRwDQOu4R5K5W8k=;
 b=jMBtot9QY60/UMSp1XUsi43pPBsCAbzGsJnOktvHUEAKkn22jKkgWQKFKrRzs38Rm4dvSZCHJ
 d9kAEtpYB50ACrusHa9/B1tRk0plTyJkwvFDcIglX1xw4ucX8TPs3my
X-Developer-Key: i=nemu1.2500.o.o@gmail.com; a=ed25519;
 pk=9wd0CUTSeF6wZ8XfZxKudI3ko8o+Fe2XFmlv3pc3Q4M=
X-Endpoint-Received: by B4 Relay for nemu1.2500.o.o@gmail.com/20261215 with auth_id=1884
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

clusternoc_parse_userbits() extracts AXPROT with the AXCACHE mask, so
error reports from the cluster NOCs show wrong protection attributes.

Use CLUSTER_NOC_AXPROT, which is already defined.

Found by code inspection with the help of Claude Code, which also
drafted the fix and this message.

Fixes: b71344221466 ("soc/tegra: cbb: Add CBB 1.0 driver for Tegra194")
Cc: stable@vger.kernel.org
Signed-off-by: Minase Ray <nemu1.2500.o.o@gmail.com>
---
 drivers/soc/tegra/cbb/tegra194-cbb.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/soc/tegra/cbb/tegra194-cbb.c b/drivers/soc/tegra/cbb/tegra194-cbb.c
index 349db7a61..5ec1fd081 100644
--- a/drivers/soc/tegra/cbb/tegra194-cbb.c
+++ b/drivers/soc/tegra/cbb/tegra194-cbb.c
@@ -1655,7 +1655,7 @@ static void cbbcentralnoc_parse_userbits(struct tegra194_cbb_userbits *usrbits,
 static void clusternoc_parse_userbits(struct tegra194_cbb_userbits *usrbits, u32 elog_5)
 {
 	usrbits->axcache = FIELD_GET(CLUSTER_NOC_AXCACHE, elog_5);
-	usrbits->axprot = FIELD_GET(CLUSTER_NOC_AXCACHE, elog_5);
+	usrbits->axprot = FIELD_GET(CLUSTER_NOC_AXPROT, elog_5);
 	usrbits->falconsec = FIELD_GET(CLUSTER_NOC_FALCONSEC, elog_5);
 	usrbits->grpsec = FIELD_GET(CLUSTER_NOC_GRPSEC, elog_5);
 	usrbits->vqc = FIELD_GET(CLUSTER_NOC_VQC, elog_5);

---
base-commit: 18bc3012f24ca15c0650f707cbaf55e49d3d64f8
change-id: 20261215-tegra-cbb-axprot-438b2c8ca7d7

Best regards,
--  
Minase Ray <nemu1.2500.o.o@gmail.com>

