From: Vyacheslav Yurkov <V.Yurkov.EXT@bruker.com>
Subject: [PATCH v4 0/2] Add Altera timeout bridge driver
Date: Thu, 24 Dec 2026 09:35:00 +0000
Message-Id: <20261224-feature-timeout-ip-v4-0-aa195b1a6542@bruker.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAETnLGsC/33NQQ6CMBCF4auQrq3ptEDBlfcwLkqZSmOgpECjI
 dzdwkaNxOX/kvlmJgN6iwM5JTPxGOxgXRcjPSREN6q7IbV1bMIZz4ExQQ2qcfJIR9uim0Zqeyp
 VKXLBauRlSeJh79HYx4ZerrEbO4zOP7cfAdb1LxeAMloUQmoBUGcSzpWf7uiP2rVk9QL/MDjsG
 jwaiglZISvKDIofQ7wN4GzXEKthjNZ5miqT4ZexLMsL8ZAooD0BAAA=
X-Change-ID: 20261003-feature-timeout-ip-7a93630de299
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Vyacheslav Yurkov <uvv.mail@gmail.com>, 
 Vyacheslav Yurkov <V.Yurkov.EXT@bruker.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798104908; l=1997;
 i=V.Yurkov.EXT@bruker.com; s=20260318; h=from:subject:message-id;
 bh=WcDses56xxWkb99hNP8ZF1m13/dizsRznUpKJw66jTs=;
 b=OKk+J1sLHGyDxqOtB6BUbxre85n1ZSPnXqhrS3DQVbcxVOsGRRNBMPHdv7Kt8nTRbyDeaLtu6
 pqsgOuorXBwDVT3WyAmzF09e92LD+ujixz5ALHg1Ih8VuBhrzH+9I8G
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
 drivers/bus/altera-timeout-bridge.c                | 184 +++++++++++++++++++++
 6 files changed, 312 insertions(+)
---
base-commit: 19ccdec18fd37b0d8444f1eccf231f2e344450a2
change-id: 20261003-feature-timeout-ip-7a93630de299

Best regards,
-- 
Vyacheslav Yurkov <V.Yurkov.EXT@bruker.com>

