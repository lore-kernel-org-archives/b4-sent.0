From: Zhongyuan Zhang <zhongyuan026@gmail.com>
Date: Tue, 08 Dec 2026 19:46:22 +0100
Subject: [PATCH] wifi: ath12k: skip hardware rfkill setup on the Xiaomi 13
 Ultra
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-upstream-ishtar-ath12k-v1-1-c884a13a310b@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ6CMBBFr0Jm7UTaSI1exbiYlsFWQyUzxZAQ7
 i7V5fv5762gLIkVrs0Kwp+k6Z13MIcGQqT8YEz9zmBb64xtTzhPWoRpxKSxkCCVaOwLz6E3rgt
 uoEsHuzwJD2n5hW/3P+vsnxxKrdWHJ2X0QjnEOmVeynEkLSywbV/IPRmamAAAAA==
X-Change-ID: 20261204-upstream-ishtar-ath12k-7cd165c6fa95
To: Jeff Johnson <jjohnson@kernel.org>
Cc: linux-wireless@vger.kernel.org, ath12k@lists.infradead.org, 
 phone-devel@vger.kernel.org, Zhongyuan Zhang <zhongyuan026@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796755583; l=1975;
 i=zhongyuan026@gmail.com; s=20261204; h=from:subject:message-id;
 bh=RN87zal1u4esQSWUtyapd1aBpgeIdSRpcu73lUB8/gs=;
 b=Dd3gjxrvInIoG8idKZ3AehKJt9BcU6gRxZjodvTD7LOCvz02AyMML1+xKSy1A3J2wY7eEHLlc
 S98muKRiLDTDOFb0HGzVhOHCZcU5q8WvbPpOdfsH0fsu8Jx4nE9Hr7E
X-Developer-Key: i=zhongyuan026@gmail.com; a=ed25519;
 pk=LXUzJruFhHk72kGUipnMzWjZmowP81WocjfgTfEt5CU=
X-Endpoint-Received: by B4 Relay for zhongyuan026@gmail.com/20261204 with auth_id=1741
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the Xiaomi 13 Ultra (SM8550, WCN7850 on PCIe), the WCN7850
hardware rfkill input reads as "radio off", as on the Microsoft
Surface machines already in the table, so Wi-Fi stays hard-blocked
and the interface cannot be brought up:

  phy0: wlan soft=0 hard=1

Add the board to the broken rfkill table.

Tested on the Xiaomi 13 Ultra with next-20261203 and the board device
tree: without this change the interface is hard-blocked; with it the
block is gone, and the interface scans and connects to an access
point.

Assisted-by: Claude:claude-opus-5-5
Signed-off-by: Zhongyuan Zhang <zhongyuan026@gmail.com>
---
The board device tree (compatible "xiaomi,ishtar") was applied to the
qcom tree by Bjorn (commit d8c28a57051b, "arm64: dts: qcom: Add Xiaomi
13 Ultra"):
https://lore.kernel.org/r/20261204-upstream-ishtar-dts-v1-0-b11242304cd1@gmail.com

Tool use (Documentation/process/generated-content.rst): this one-line
patch and its description were prepared with an AI coding assistant,
Claude (claude-opus-5-5), credited in the Assisted-by: tag, which also
ran the test on the phone. I reviewed the patch and take responsibility
for it.
---
 drivers/net/wireless/ath/ath12k/core.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/net/wireless/ath/ath12k/core.c b/drivers/net/wireless/ath/ath12k/core.c
index 6e0bb1fecc09..bfc0edfc3257 100644
--- a/drivers/net/wireless/ath/ath12k/core.c
+++ b/drivers/net/wireless/ath/ath12k/core.c
@@ -87,6 +87,7 @@ static const struct ath12k_core_broken_rfkill_table {
 	{ ATH12K_HW_WCN7850_HW20, "microsoft,denali" },
 	{ ATH12K_HW_WCN7850_HW20, "microsoft,romulus13" },
 	{ ATH12K_HW_WCN7850_HW20, "microsoft,romulus15" },
+	{ ATH12K_HW_WCN7850_HW20, "xiaomi,ishtar" },
 	{ /* Sentinel */ }
 };
 

---
base-commit: 0b5bb03d26a268f2606e3f574b277a1105136328
change-id: 20261204-upstream-ishtar-ath12k-7cd165c6fa95

Best regards,
--  
Zhongyuan Zhang <zhongyuan026@gmail.com>

