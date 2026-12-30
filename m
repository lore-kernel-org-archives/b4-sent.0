From: Christopher Griffin <christophergriffin05@gmail.com>
Subject: [PATCH net v2 0/4] net: ipa: Four small fixes
Date: Wed, 30 Dec 2026 12:37:49 -0600
Message-Id: <20261230-ipa-four-fixes-v2-0-b62d77b7ea6a@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAH1PNWsC/3WNwQ6CMBBEf4Xs2TW0IAVP/ofhUOkCa6QlLRAN4
 d8tePY4M29mVgjkmQJckxU8LRzY2SjkKYGm17YjZBM1yFQWQsoSedTYutljy28KqCp5Mbo0gjI
 NsTR6OoLYuYOlCeqfGebHk5ppn9qxnsPk/Oe4XcQB/3tYBKZY5HlbVplSpMytGzS/zo0boN627
 QuqDRjTwwAAAA==
X-Change-ID: 20261228-ipa-four-fixes-7925da8d1e3a
To: Alex Elder <elder@kernel.org>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Manivannan Sadhasivam <mani@kernel.org>, Philipp Weber <kernel@phwe.de>, 
 Amit Bashan <bsnmyt594@gmail.com>, netdev@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798655869; l=3228;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=1v7ne+VOSbU+6/16p9dv9UMZlqOGvkW403+kS+VnYoU=;
 b=zOHrS8DGk+jIpb82D1VZWgmn4mUJX6IKY6oRRm3oXNfm+hngRpvw7a2PSdns6llWFDbW7u79K
 rC+VIrl92TAC+DoJelmUJHGW5+9sMFPN9Pp0M/daTm9npC9HGzWG2Pu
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

Philipp Weber found that the bug of patch 3 does not need a modem: any
local process can trigger it. Thanks for that, and for testing patches
1, 2 and 3 in QEMU with a simulated GSI: the bugs are gone with them [1].
Patch 4 was not covered by these tests.

Philipp Weber and Amit Bashan are also adding the missing length checks
to qmi_decode() [2][3]. Both ask that patch 3 is merged first: with the
checks alone, a request with four or five of the optional fields would be
rejected instead of answered.

This series is compile tested only by me, for arm64 with W=1, after each
patch. The same four changes have since been in the 6.18 kernel I test on
a router with an SDX72, together with patches that add its IPA version.
The modem starts, passes data and comes back after a simulated crash
there. That shows no harm done, but it does not test the bugs: I have not
seen any of the four happen on hardware.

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

[1] https://lore.kernel.org/netdev/20261229113745.322359-1-kernel@phwe.de/
[2] https://lore.kernel.org/all/20261229114547.322819-1-kernel@phwe.de/
[3] https://lore.kernel.org/all/20261221173015.381607-1-bsnmyt594@gmail.com/

---
Changes in v2:
- Patch 3: describe that a local process can trigger the bug, with the
  KASAN report from Philipp Weber, and add Cc: stable.
- No code change in any patch. Rebased on net.
- Link to v1: https://patch.msgid.link/20261228-ipa-four-fixes-v1-0-644f89377e7d@gmail.com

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
base-commit: 750d641b34bd02d1cf4d6c57919585f72db142d2
change-id: 20261228-ipa-four-fixes-7925da8d1e3a

Best regards,
--  
Christopher Griffin <christophergriffin05@gmail.com>

