From: Christopher Griffin <christophergriffin05@gmail.com>
Subject: [PATCH net 0/4] net: ipa: Four small fixes
Date: Mon, 28 Dec 2026 09:46:55 -0600
Message-Id: <20261228-ipa-four-fixes-v1-0-644f89377e7d@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAG+EMmsC/yWMQQrCQBAEvxL67IA7oka/Ih7WbEfHwybsJCKE/
 N1Vj1VN9QJnMTrOzYLCl7kNuULYNOgeMd8plipDt3oIqq3YGKUf5iK9velyPOk+xTYF7iJqNBb
 +htpckDnh+pc+357spu8V1vUDO6rPx3cAAAA=
X-Change-ID: 20261228-ipa-four-fixes-7925da8d1e3a
To: Alex Elder <elder@kernel.org>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: netdev@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798472816; l=1927;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=NasJ6EPX2hXNO7u9sB9RJ4uZ+Tes4GcoQBMz8HOo2vA=;
 b=vAYuKpBCNXX6Rw+Vu5EtLJjRn8pnkezDOU3ZlvNpPibJ1ODDSuaeON9CQfGtKDmeNhfyhKYDT
 1faZX1r+sP9BqmsrF+PGSJUIoEsThqZvySuUxW0gTdBf9IrTjx/NsIo
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Four bugs found by reading the driver while adding support for another
IPA version. Each patch stands alone.

Patch 1 matters after a crash of the modem: the wrong entries of the
filter tables are reset then, and with IPA v5.0 and v5.5 one of the
writes lands in the next table. Patch 2 is about cleaning up after an
error while probing. Patches 3 and 4 are about the messages exchanged
with the modem.

Compile tested only, for arm64 with W=1, after each patch. None of this
has run on hardware, and I have not seen any of the four bugs happen.

The limits for reads in QSB_MAX_READS had a bug as well. It is fixed
already, by commit 28180aece46c ("net: ipa: preserve DDR QSB_MAX_READS
fields when configuring PCIe"), so it is not part of this series.

A question, as I have no hardware to try it on: the limits for IPA v5.5
in ipa_qsb_data[] look as if reads and writes were swapped. The driver
has no limit for writes, and 12 (DDR) and 8 (PCIe) for reads. The vendor
driver has 12 and 8 for writes, and 16 for reads, which does not fit the
field and becomes 0, no limit. Is that on purpose?

This work was written with Claude, an AI coding assistant, from the
analysis to the text.

---
Christopher Griffin (4):
      net: ipa: Reset the right slots of the filter tables
      net: ipa: Clean up the right channels when gsi_channel_init() fails
      net: ipa: Make room for a full INDICATION_REGISTER request
      net: ipa: Send the plain size of the statistics regions to the modem

 drivers/net/ipa/gsi.c         | 8 +++++---
 drivers/net/ipa/ipa_qmi.c     | 4 ++--
 drivers/net/ipa/ipa_qmi_msg.h | 2 +-
 drivers/net/ipa/ipa_table.c   | 6 ++++--
 4 files changed, 12 insertions(+), 8 deletions(-)
---
base-commit: 38541e1876059ae879107224d2e9e86d11bb7504
change-id: 20261228-ipa-four-fixes-7925da8d1e3a

Best regards,
--  
Christopher Griffin <christophergriffin05@gmail.com>

