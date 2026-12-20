From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH v2 0/4] phy: samsung-usb2: Add Exynos7420 HSIC PHY and
 FSYS0 clocks
Date: Sun, 20 Dec 2026 14:54:38 +0000
Message-Id: <20261220-phy-samsung-usb2-exynos7420-hsic-v2-0-54976033741d@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42PTW6DMBCFr4JmXUf2YHCUVe9RZeGfMbgqkHoAB
 UXcvQ7JAbr8NE/fe/MAppyI4VI9INOaOE1jAfyowPd27EikUBhQYqsQpbj1m2A78DJ2YmGHgu7
 bOLHR5dZz8sJh62VdR2rQQtHcMsV0Pyq+ri/mxX2Tn5/edyLT71K651cMnGUSfhqGNF8q6dF5Q
 8bEs9VlRBPaYGtjpT4XimRC0I5Qw9PeJ56nvB3/rOqQ/X/6qoQUGqlplKEopfrsBpt+TmUJXPd
 9/wMv0xddLgEAAA==
X-Change-ID: 20261220-phy-samsung-usb2-exynos7420-hsic-b26c033fe52a
To: jbrunet+clk@baylibre.com, robh@kernel.org, peter.griffin@linaro.org, 
 bmasney+clk@redhat.com, sboyd@kernel.org, s.nawrocki@samsung.com, 
 vkoul@kernel.org, conor+dt@kernel.org, krzk+dt@kernel.org, 
 cw00.choi@samsung.com
Cc: linux-samsung-soc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-phy@lists.infradead.org, 
 linux-clk@vger.kernel.org, m.szyprowski@samsung.com, 
 devicetree@vger.kernel.org, alim.akhtar@samsung.com, mani@kernel.org, 
 neil.armstrong@linaro.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797778479; l=2306;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=487gg4kpflg/Og6HnQMMtFW3O+yC9C9OyW6lg1wa9/w=;
 b=C09OT+uqm67t7aZ/sODJOtTMSn1zryJuMiYm7OGHi03/nzokrIW5OowtevWXfA1LHQ3/mYbTH
 hCizfXIqudRAND9RnKhvqz2M7w553+wGg0nxZHjuAzdrkPhNS8KQfyi
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The internal modem connects to the USB host via HSIC. The first pair
of patches supplies the FSYS0 clocks. The second pair describes the
nine PHY inputs and adds the Exynos7420 power sequence.

Samsung universal7420 lists the bus and bridge clocks on both the
host and PHY nodes in arch/arm64/boot/dts/exynos7420.dtsi. The PHY
also programs the EHCI interface during power-up. Keep the clocks
available throughout this sequence. The Exynos7420 CAL path releases
host reset before setting up HSIC without a separate reset pulse.
The legacy Exynos5250 path uses a different sequence.

Changes in v2
- Preserve FSYS0_NR_CLK and size the provider from the last ID.
- Rename the two 60 MHz inputs to free and hsic_phy.
- Select a separate Exynos7420 object and explain the reset sequence
  and shared clock requirements. No reset timing or gate changes.
- Link to v1: https://lore.kernel.org/r/20261220-phy-samsung-usb2-exynos7420-hsic-v1-0-42e5517ef001@gmail.com

OpenAI Codex (GPT-6) assisted with review, code, commit messages and
local validation. These revisions have not been tested on hardware.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
Jiang Tianyou (4):
      dt-bindings: clock: exynos7: Add FSYS0 USB host and HSIC IDs
      clk: samsung: exynos7: Add the FSYS0 HSIC and USB host clocks
      dt-bindings: phy: samsung,usb2-phy: Describe Exynos7420 HSIC
      phy: samsung-usb2: Add Exynos7420 HSIC support

 .../devicetree/bindings/phy/samsung,usb2-phy.yaml  |  52 ++++++-
 drivers/clk/samsung/clk-exynos7.c                  |  79 ++++++++++-
 drivers/clk/samsung/clk-pll.c                      |   4 +
 drivers/phy/samsung/Kconfig                        |   5 +
 drivers/phy/samsung/Makefile                       |   1 +
 drivers/phy/samsung/phy-exynos7420-usb2.c          | 156 +++++++++++++++++++++
 drivers/phy/samsung/phy-samsung-usb2.c             |  71 +++++++++-
 drivers/phy/samsung/phy-samsung-usb2.h             |  14 +-
 include/dt-bindings/clock/exynos7-clk.h            |  12 ++
 9 files changed, 382 insertions(+), 12 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-phy-samsung-usb2-exynos7420-hsic-b26c033fe52a

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

