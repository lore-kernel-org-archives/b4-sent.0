From: Robert Ijtsma <robertijtsma@gmail.com>
Subject: [PATCH net-next v2 0/5] net: ipa: QSB_MAX_READS fix and IPA v4.1
 post-review cleanups
Date: Mon, 14 Dec 2026 22:35:43 +0100
Message-Id: <20261214-qcom-ipa-sc8180x-qsb-v2-0-7d2f24402a73@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32OzQ6CMBCEX4Xs2TVtRX48+R6GQ6kLrNECbSUYw
 rtb8O5xMvPNzAKeHJOHS7KAo4k99zYKdUjAdNq2hHyPGpRQmVQiw9H0L+RBozeFLMSMo68xN6W
 kVKu6kAIiOjhqeN5rb2ApoKU5QPVz/Lt+kAlb65bt2IfeffYHk9yJ/2OTRIEiN0V6bhp9yspr+
 9L8PMYsVOu6fgGzkTwg1AAAAA==
X-Change-ID: 20261206-qcom-ipa-sc8180x-qsb-7c91e4a2b810
To: Alex Elder <elder@kernel.org>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, netdev@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Robert Ijtsma <robertijtsma@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797284145; l=2698;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=v/i5BXX81OwyQTy6trvuBExkpuECMfklKiwjUHMzW6s=;
 b=TfO0XI8ynGNXvES4LFeOG9PdV44z35cWrcpitdGr9wIHFHCBDzYC2mikFwZhxZ4xrxxqfih19
 +GDU9iLA6R5CdNwwZTudR9gp9TIwOQtTtMw7JLbWGD5UuFXJXzbu+IT
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fix a register-encoding bug in ipa_hardware_config_qsb() uncovered during
review of v1, and address the remaining post-review comments from Alex
Elder on the SC8180X (IPA v4.1) series (commits 46cc04db0cb0 ..
294cb48bac47):

1. Preserve the DDR master's GEN_QMB_0_MAX_READS and
   GEN_QMB_0_MAX_READS_BEATS fields in QSB_MAX_READS by OR-ing ('|=')
   rather than assigning ('=') GEN_QMB_1_MAX_READS when data->qsb_count > 1.
2. Set .max_reads_beats = 120 on IPA_QSB_MASTER_DDR in ipa_data-v4.1.c.
3. Drop the unused group 2 (IPA_RSRC_GROUP_SRC_UNUSED_2) HPS_DMARS limit
   in ipa_data-v4.1.c in its own commit.
4. Expand ipa_mem_local_data[] to the multi-line struct initializer style
   used across drivers/net/ipa/data/ and drop the AP_HEADER comment.
5. Align copyright, field indentation, reserved-bit comments, and
   register-offset ordering in ipa_reg-v4.1.c with drivers/net/ipa/reg/.

Note: FLAVOR_0 at 0x00000210 is confirmed present on SC8180X hardware;
ipa_endpoint_config() decodes MAX_CONS_PIPES, MAX_PROD_PIPES, and
PROD_LOWEST from it at probe.

Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
Changes in v2:
- Add patch 1/5 fixing ipa_hardware_config_qsb() to use '|=' instead of
  '=' when encoding GEN_QMB_1_MAX_READS into QSB_MAX_READS, so DDR
  max_reads and max_reads_beats are actually written to hardware on
  multi-QSB-master SoCs (Sashiko AI review).
- Split the intentional removal of IPA_RSRC_GROUP_SRC_UNUSED_2 from
  IPA_RESOURCE_TYPE_SRC_HPS_DMARS into patch 3/5 with an explicit commit
  message documenting the SRC_RSRC_GRP_23_RSRC_TYPE change, keeping
  patch 4/5 a pure style cleanup (Sashiko AI review).
- Update Alex Elder's Suggested-by address to match MAINTAINERS and drop
  the Fixes tag from the max_reads_beats configuration refinement.
- Link to v1: https://patch.msgid.link/20261206-qcom-ipa-sc8180x-qsb-v1-0-07c845ffa369@gmail.com

---
Robert Ijtsma (5):
      net: ipa: preserve DDR QSB_MAX_READS fields when configuring PCIe
      net: ipa: set DDR max_reads_beats to 120 for IPA v4.1
      net: ipa: drop unused group 2 HPS_DMARS limit for IPA v4.1
      net: ipa: clean up IPA v4.1 configuration data style
      net: ipa: clean up IPA v4.1 register definition formatting

 drivers/net/ipa/data/ipa_data-v4.1.c | 175 ++++++++++++++++++++++++++++-------
 drivers/net/ipa/ipa_main.c           |   2 +-
 drivers/net/ipa/reg/ipa_reg-v4.1.c   |  77 ++++++++-------
 3 files changed, 186 insertions(+), 68 deletions(-)
---
base-commit: 76c4fde2458287eb92924f35fe7888e5fc427ed5
change-id: 20261206-qcom-ipa-sc8180x-qsb-7c91e4a2b810

Best regards,
--  
Robert Ijtsma <robertijtsma@gmail.com>

