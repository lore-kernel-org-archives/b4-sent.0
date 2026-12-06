From: Robert Ijtsma <robertijtsma@gmail.com>
Date: Sun, 06 Dec 2026 20:31:42 +0100
Subject: [PATCH net-next 1/3] net: ipa: set DDR max_reads_beats to 120 for
 IPA v4.1
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-qcom-ipa-sc8180x-qsb-v1-1-07c845ffa369@gmail.com>
References: <20261206-qcom-ipa-sc8180x-qsb-v1-0-07c845ffa369@gmail.com>
In-Reply-To: <20261206-qcom-ipa-sc8180x-qsb-v1-0-07c845ffa369@gmail.com>
To: Alex Elder <elder@kernel.org>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 linux-arm-msm@vger.kernel.org, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Robert Ijtsma <robertijtsma@gmail.com>, 
 Alex Elder <elder@kernel.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796585503; l=1345;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=/bCYnNSW/8uOGbWZAqkbLDYmCXPAoE+jTjAq6pqkB+k=;
 b=E4ZwaedAiWH5WT5+uUuljdBkHAStvV/8G1WO071C5+SidrMqyvTrq4AgjHSd5MHjqy73Fb9JJ
 EtaStAfx7W3CCQ20GtEuzePRuizzvjILKAaoQm57TCJzFLAQAmBeF4j
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

IPA v4.0 and newer program GEN_QMB_0_MAX_READS_BEATS in QSB_MAX_READS
from ipa_qsb_data[IPA_QSB_MASTER_DDR].max_reads_beats. Leaving
max_reads_beats unset in ipa_data-v4.1.c writes 0 instead of the
120-beat DDR read limit used on SC8180X / SM8150 (IPA v4.1).

Set .max_reads_beats = 120 on IPA_QSB_MASTER_DDR in ipa_data-v4.1.c.

Fixes: 294cb48bac47 ("net: ipa: add SC8180X (IPA v4.1) configuration data")
Suggested-by: Alex Elder <elder@riscstar.com>
Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
 drivers/net/ipa/data/ipa_data-v4.1.c | 10 ++++++----
 1 file changed, 6 insertions(+), 4 deletions(-)

diff --git a/drivers/net/ipa/data/ipa_data-v4.1.c b/drivers/net/ipa/data/ipa_data-v4.1.c
index 9e12419684d7..bc10d29a39c8 100644
--- a/drivers/net/ipa/data/ipa_data-v4.1.c
+++ b/drivers/net/ipa/data/ipa_data-v4.1.c
@@ -48,12 +48,14 @@ enum ipa_rsrc_group_id {
 /* QSB configuration data for an SoC having IPA v4.1 */
 static const struct ipa_qsb_data ipa_qsb_data[] = {
 	[IPA_QSB_MASTER_DDR] = {
-		.max_writes	= 8,
-		.max_reads	= 12,
+		.max_writes		= 8,
+		.max_reads		= 12,
+		.max_reads_beats	= 120,
 	},
 	[IPA_QSB_MASTER_PCIE] = {
-		.max_writes	= 4,
-		.max_reads	= 12,
+		.max_writes		= 4,
+		.max_reads		= 12,
+		/* no outstanding read byte (beat) limit */
 	},
 };
 

-- 
2.56.1

