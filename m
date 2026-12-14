From: Robert Ijtsma <robertijtsma@gmail.com>
Date: Mon, 14 Dec 2026 22:35:46 +0100
Subject: [PATCH net-next v2 3/5] net: ipa: drop unused group 2 HPS_DMARS
 limit for IPA v4.1
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-qcom-ipa-sc8180x-qsb-v2-3-7d2f24402a73@gmail.com>
References: <20261214-qcom-ipa-sc8180x-qsb-v2-0-7d2f24402a73@gmail.com>
In-Reply-To: <20261214-qcom-ipa-sc8180x-qsb-v2-0-7d2f24402a73@gmail.com>
To: Alex Elder <elder@kernel.org>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, netdev@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Robert Ijtsma <robertijtsma@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797284145; l=1248;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=bCtdYFEaEDX0S+4grO5rZsHerVoWuIVtoOTxex4wuBs=;
 b=kjuHJvz11yaVgIEvgMFJV+x/Snhx1nw0XGjFsLyHQBrvcRjUYfDNRTSNlU1OpOVHsM6fjCTxn
 qh+Rc4p9pVMD8Gr6SYRzq6sSM41Yph3ASbtAUetcfpgD7Y/SubbslSr
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On IPA v4.1, source resource group 2 (IPA_RSRC_GROUP_SRC_UNUSED_2) is
unused and allocates 0 packet contexts, descriptor lists, descriptor
buffers, and ACK entries, so no endpoint can operate in that group.

Omit the stray { 0, 63 } IPA_RSRC_GROUP_SRC_UNUSED_2 entry carried over
from downstream in IPA_RESOURCE_TYPE_SRC_HPS_DMARS. This programs
X_MAX_LIM to 0 rather than 63 in SRC_RSRC_GRP_23_RSRC_TYPE for
HPS_DMARS (0x3f000000 instead of 0x3f003f00), matching the other source
resource types for group 2.

Suggested-by: Alex Elder <elder@kernel.org>
Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
 drivers/net/ipa/data/ipa_data-v4.1.c | 3 ---
 1 file changed, 3 deletions(-)

diff --git a/drivers/net/ipa/data/ipa_data-v4.1.c b/drivers/net/ipa/data/ipa_data-v4.1.c
index bc10d29a39c8..1ecafa42cc55 100644
--- a/drivers/net/ipa/data/ipa_data-v4.1.c
+++ b/drivers/net/ipa/data/ipa_data-v4.1.c
@@ -214,9 +214,6 @@ static const struct ipa_resource ipa_resource_src[] = {
 		.limits[IPA_RSRC_GROUP_SRC_UL_DL] = {
 			.min = 0,	.max = 63,
 		},
-		.limits[IPA_RSRC_GROUP_SRC_UNUSED_2] = {
-			.min = 0,	.max = 63,
-		},
 		.limits[IPA_RSRC_GROUP_SRC_UC_RX_Q] = {
 			.min = 0,	.max = 63,
 		},

-- 
2.56.1

