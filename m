From: Robert Ijtsma <robertijtsma@gmail.com>
Subject: [PATCH net-next 0/3] net: ipa: IPA v4.1 post-review fixups
Date: Sun, 06 Dec 2026 20:31:41 +0100
Message-Id: <20261206-qcom-ipa-sc8180x-qsb-v1-0-07c845ffa369@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWOwQ7CIBBEf6XZs5sAMRX9FeOB4mrXRGhZNJiGf
 xf0+DIzL7OBUGISOA0bJHqzcAwN9G4AP7twJ+RrYzDKjNqoEVcfn8iLQ/FWW1VwlQkP/qhp78x
 ktYI2XRLduPy0ZwiUMVDJcPkn8poe5HO39u7MkmP69Ae11i/Y/nkIkQAAAA==
X-Change-ID: 20261206-qcom-ipa-sc8180x-qsb-7c91e4a2b810
To: Alex Elder <elder@kernel.org>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 linux-arm-msm@vger.kernel.org, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Robert Ijtsma <robertijtsma@gmail.com>, 
 Alex Elder <elder@kernel.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796585503; l=1474;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=BfXjY5SSWM+horXykaysEZ2QdaGv33shscHg1WwI/OY=;
 b=h96QwPEWow54z1332E36G8tKwA3t5AMEJABJfLDKYTL2cdcHs7XANGeAh6pNrFzyVaHOGr6Wo
 qra68/UTbw2C++IxBWK0Vze0PXUcjpsvzrb6YxqHQl1Ndv3rkY4Vgn3
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Address the remaining review comments from Alex Elder that arrived
shortly before v2 of the SC8180X (IPA v4.1) series (commits 46cc04db0cb0
.. 294cb48bac47) was applied to net-next:

1. Set .max_reads_beats = 120 on IPA_QSB_MASTER_DDR in ipa_data-v4.1.c.
2. Omit the unused IPA_RSRC_GROUP_SRC_UNUSED_2 limit in
   IPA_RESOURCE_TYPE_SRC_HPS_DMARS, expand ipa_mem_local_data[] to the
   multi-line initializer style used across drivers/net/ipa/data/, and
   drop the AP_HEADER comment.
3. Update copyright, field alignment, reserved-bit comments, and
   register-offset ordering in ipa_reg-v4.1.c to match the other
   drivers/net/ipa/reg/ files.

Note: FLAVOR_0 at 0x00000210 is confirmed present on SC8180X hardware;
ipa_endpoint_config() decodes MAX_CONS_PIPES, MAX_PROD_PIPES, and
PROD_LOWEST from it at probe.

Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
Robert Ijtsma (3):
      net: ipa: set DDR max_reads_beats to 120 for IPA v4.1
      net: ipa: clean up IPA v4.1 configuration data style
      net: ipa: clean up IPA v4.1 register definition formatting

 drivers/net/ipa/data/ipa_data-v4.1.c | 175 ++++++++++++++++++++++++++++-------
 drivers/net/ipa/reg/ipa_reg-v4.1.c   |  77 ++++++++-------
 2 files changed, 185 insertions(+), 67 deletions(-)
---
base-commit: 76c4fde2458287eb92924f35fe7888e5fc427ed5
change-id: 20261206-qcom-ipa-sc8180x-qsb-7c91e4a2b810

Best regards,
--  
Robert Ijtsma <robertijtsma@gmail.com>

