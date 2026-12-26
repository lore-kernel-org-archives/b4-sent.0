From: Vyacheslav Yurkov <V.Yurkov.EXT@bruker.com>
Subject: [PATCH v5 0/2] Add Altera timeout bridge driver
Date: Sat, 26 Dec 2026 08:24:35 +0000
Message-Id: <20261226-feature-timeout-ip-v5-0-8bdfccb30891@bruker.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAMN5L2sC/33NTQ6CMBCG4auYrq3pTFugrryHcVHKVBujkPITj
 eHuFjdoIC7fL5lnXqylGKhl+82LRRpCG+p7Cr3dMHex9zPxUKVmKDADIST3ZLs+Eu/Cjeq+46H
 huTUyk6IiNIalwyaSD48PejylvoS2q+Pz82OAaf3LDcAFLwqZOwlQ6RwOZeyvFHeuvrHJG/DLQ
 Fg1MBlWyLwkURgNxcKQswEoVg05Gd47lyllvaaFoWYDUa0aajIsGF2CzbTCH2Mcxzd/ytuRgQE
 AAA==
X-Change-ID: 20261003-feature-timeout-ip-7a93630de299
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Vyacheslav Yurkov <uvv.mail@gmail.com>, 
 Vyacheslav Yurkov <V.Yurkov.EXT@bruker.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798273485; l=2156;
 i=V.Yurkov.EXT@bruker.com; s=20260318; h=from:subject:message-id;
 bh=G/CsrVlDY+ASoXLumzlF4r3Gz+sMB3adVsWmb6X5p0s=;
 b=6QJS9L52TjNrvl3uMG+5JoOZLkAp4X36cdylRG6FDKqQES/SudIHcba21f1rSF6u2XN/uoIov
 koIAf3eR78IA+KAp95XnnQcozpOIsXqxbDuw5X28R1SAYelBxPw5Vcf
X-Developer-Key: i=V.Yurkov.EXT@bruker.com; a=ed25519;
 pk=snJmgYVOKlp7aQtK9tWnEI7QTYxpPpJJvxdVsnxA7Fk=
X-Endpoint-Received: by B4 Relay for V.Yurkov.EXT@bruker.com/20260318 with auth_id=686
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds support for the Altera's AXI Timeout Bridge IP. 

The timeout bridge connects an Axi bus to the HPS and provides a
downstream address space for devices implemented in the FPGA. The
bridge also exposes status information and generates an interrupt when
a timeout occurs.

The driver registers the timeout bridge as a bus and allows child
devices behind the bridge to be described as the child nodes in the
device tree.

The latest bridge documentation (as of November 2026):
https://docs.altera.com/r/docs/683609/26.1/quartus-prime-pro-edition-user-guide-platform-designer/axi-timeout-bridge-ip

Signed-off-by: Vyacheslav Yurkov <V.Yurkov.EXT@bruker.com>
---
Changes in v5:
- Use scoped_guard macro for the spinlock
- Link to v4: https://lore.kernel.org/r/20261224-feature-timeout-ip-v4-0-aa195b1a6542@bruker.com

Changes in v4:
- Adjust compatible string to the Quartus version
- Use a new devm_kzalloc_obj.
- Link to v3: https://lore.kernel.org/r/20261120-feature-timeout-ip-v3-0-affcc644af5e@bruker.com

Changes in v3:
- Addressed sashiko findings.
- Link to v2: https://lore.kernel.org/r/20261021-feature-timeout-ip-v2-0-a037be089518@bruker.com

Changes in v2:
- Address review notes
- Simplify error handling
- Provide better description for DT Schema
- Link to v1: https://lore.kernel.org/r/20261003-feature-timeout-ip-v1-0-8837c311d571@bruker.com

---
Vyacheslav Yurkov (2):
      dt-bindings: bus: Add Altera AXI Timeout Bridge
      bus: Add Altera AXI Timeout Bridge driver

 .../ABI/testing/sysfs-driver-altera-timeout-bridge |  21 +++
 .../bindings/bus/altr,axi-timeout-bridge-22.2.yaml |  86 ++++++++++
 MAINTAINERS                                        |   7 +
 drivers/bus/Kconfig                                |  13 ++
 drivers/bus/Makefile                               |   1 +
 drivers/bus/altera-timeout-bridge.c                | 183 +++++++++++++++++++++
 6 files changed, 311 insertions(+)
---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261003-feature-timeout-ip-7a93630de299

Best regards,
-- 
Vyacheslav Yurkov <V.Yurkov.EXT@bruker.com>

