From: Robert Ijtsma <robertijtsma@gmail.com>
Date: Mon, 14 Dec 2026 22:35:45 +0100
Subject: [PATCH net-next v2 2/5] net: ipa: set DDR max_reads_beats to 120
 for IPA v4.1
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-qcom-ipa-sc8180x-qsb-v2-2-7d2f24402a73@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797284145; l=1305;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=EpCIJbpO/mpdyUQ1E6aRwyTnsn+siroBG/r1z7i+I6U=;
 b=iRQBE4FJL4ajuhDH5izUGg1nvcrXbVsH4EDemiizfP4I/1MkX49MxFqesAvwaJHCkpD+IVkHX
 /+m+EkwIpG/CpAQD0HxjWkCuRoZ6+KuZxqEWDin+p4r8fGkDYPlZIBx
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

IPA v4.0 and newer program GEN_QMB_0_MAX_READS_BEATS in QSB_MAX_READS
from ipa_qsb_data[IPA_QSB_MASTER_DDR].max_reads_beats. Leaving
max_reads_beats unset in ipa_data-v4.1.c leaves the DDR read beat limit
disabled (0) instead of programming the 120-beat limit used on
SC8180X / SM8150 (IPA v4.1).

Set .max_reads_beats = 120 on IPA_QSB_MASTER_DDR in ipa_data-v4.1.c.

Suggested-by: Alex Elder <elder@kernel.org>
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

