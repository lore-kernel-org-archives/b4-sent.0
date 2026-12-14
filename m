From: Robert Ijtsma <robertijtsma@gmail.com>
Date: Mon, 14 Dec 2026 22:35:44 +0100
Subject: [PATCH net-next v2 1/5] net: ipa: preserve DDR QSB_MAX_READS
 fields when configuring PCIe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-qcom-ipa-sc8180x-qsb-v2-1-7d2f24402a73@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797284145; l=1934;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=4mMPY/Z1rHXqT9/opzBnMAc1wqqp8Q6QobzEzZ9J0nM=;
 b=mh/XF8j3NR/5J3K09HttF4AxmYINBVS24UxalNrkWTZHicv3NwDW9GAFmKVReSzsi7W4k0Gn9
 kBa8yiRmt3DCqdSJJ/wiGTn+bCzgOrRWwEULZtoZE0gs9yGYM9gknnJ
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In ipa_hardware_config_qsb(), GEN_QMB_0_MAX_READS and (on IPA v4.0+)
GEN_QMB_0_MAX_READS_BEATS are encoded into val for the DDR QSB master
before the data->qsb_count > 1 branch encodes the PCIe QSB master
fields. However, commit 62b9c009a862 ("net: ipa: define some more IPA
register fields") replaced '|=' with '=' when encoding
GEN_QMB_1_MAX_READS, overwriting the DDR master's max_reads and
max_reads_beats fields in QSB_MAX_READS back to 0 on every SoC that
defines both DDR and PCIe QSB masters.

Use '|=' when encoding GEN_QMB_1_MAX_READS, matching QSB_MAX_WRITES
immediately above.

In QSB_MAX_READS, a field value of 0 means no limit (hardware max), so
leaving the DDR fields at 0 has not caused a runtime failure in the
wild; target net-next without a Fixes tag alongside the IPA v4.1 QSB
configuration update that depends on it.

This issue was discovered by the Sashiko AI code review agent while
reviewing the IPA v4.1 QSB configuration patch, and confirmed by manual
code inspection of ipa_hardware_config_qsb() against the QSB_MAX_READS
register field definitions. Compile-tested only.

Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
 drivers/net/ipa/ipa_main.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/net/ipa/ipa_main.c b/drivers/net/ipa/ipa_main.c
index fa26f36f64e5..fd1c2dae1c55 100644
--- a/drivers/net/ipa/ipa_main.c
+++ b/drivers/net/ipa/ipa_main.c
@@ -317,7 +317,7 @@ ipa_hardware_config_qsb(struct ipa *ipa, const struct ipa_data *data)
 		val |= reg_encode(reg, GEN_QMB_0_MAX_READS_BEATS,
 				  data0->max_reads_beats);
 	if (data->qsb_count > 1) {
-		val = reg_encode(reg, GEN_QMB_1_MAX_READS, data1->max_reads);
+		val |= reg_encode(reg, GEN_QMB_1_MAX_READS, data1->max_reads);
 		if (ipa->version >= IPA_VERSION_4_0)
 			val |= reg_encode(reg, GEN_QMB_1_MAX_READS_BEATS,
 					  data1->max_reads_beats);

-- 
2.56.1

