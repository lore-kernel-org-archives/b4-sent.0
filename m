From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH 0/4] phy: samsung-usb2: Add Exynos7420 HSIC PHY and FSYS0
 clocks
Date: Sun, 20 Dec 2026 09:05:33 +0000
Message-Id: <20261220-phy-samsung-usb2-exynos7420-hsic-v1-0-42e5517ef001@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/y2O2wqDMBBEf0Xy3EBcoxF/pfiQy0ZTUNusKYr47
 01rHw8znJmDEcaAxLriYBHfgcIyZyhvBbOjngfkwWVmIKApAQR/jjsnPVGaB57IAMdtnxdSMmc
 jBcsNNFZUlccaNMuaZ0Qftt/Evb+YknmgXb/efyPiK+Xt9aoxowm5XaYprF0hLBirUCnfaplP1
 K5xulJayDaTR+WcNAiS9ef5AUFy3YrQAAAA
X-Change-ID: 20261220-phy-samsung-usb2-exynos7420-hsic-b26c033fe52a
To: robh@kernel.org, jbrunet+clk@baylibre.com, krzk+dt@kernel.org, 
 vkoul@kernel.org, sboyd@kernel.org, s.nawrocki@samsung.com, 
 cw00.choi@samsung.com, conor+dt@kernel.org, bmasney+clk@redhat.com, 
 peter.griffin@linaro.org
Cc: neil.armstrong@linaro.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, m.szyprowski@samsung.com, 
 alim.akhtar@samsung.com, linux-clk@vger.kernel.org, mani@kernel.org, 
 linux-phy@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 linux-samsung-soc@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797757533; l=1789;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=80c78w4gOhtrMRGc4yp+93g/Y5Cq8wvHSsEeRB56ynY=;
 b=R1W8MlVujbR8wULokaI4eaKGp9mYI+hipz7hIAInb6h+t1QKNA4MXfAzxL/OxByKWzRoTViGl
 jeHytCoCDYADikTFlteeTJtosy631npTmdV46pAyMYg0P/7e1vwmfK0
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The Galaxy S6 internal modem uses the Exynos7420 HSIC link. Patches
1 and 2 describe and implement its FSYS0 clocks. Patches 3 and 4 add
the nine-clock PHY binding and driver using the common clock framework.
These pairs can build independently. Both are needed to use the PHY
on a board. The PHY shares a PMU register with USB3.

OpenAI Codex (GPT-6) assisted with a review of kernel conflicts,
matching, error paths and submission rules, then revised the code,
bindings and commit messages. Checks included git apply, checkpatch,
arm64 W=1 object builds and targeted DT schema validation. These
revisions have not been tested on hardware.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
Jiang Tianyou (4):
      dt-bindings: clock: exynos7: Add FSYS0 USB host and HSIC IDs
      clk: samsung: exynos7: Add the FSYS0 HSIC and USB host clocks
      dt-bindings: phy: samsung,usb2-phy: Describe Exynos7420 HSIC
      phy: samsung-usb2: Add Exynos7420 HSIC support

 .../devicetree/bindings/phy/samsung,usb2-phy.yaml  |  52 ++++++++-
 drivers/clk/samsung/clk-exynos7.c                  |  77 ++++++++++++-
 drivers/clk/samsung/clk-pll.c                      |   4 +
 drivers/phy/samsung/Kconfig                        |   2 +-
 drivers/phy/samsung/phy-exynos5250-usb2.c          | 123 +++++++++++++++++++++
 drivers/phy/samsung/phy-samsung-usb2.c             |  72 +++++++++++-
 drivers/phy/samsung/phy-samsung-usb2.h             |  14 ++-
 include/dt-bindings/clock/exynos7-clk.h            |  13 ++-
 8 files changed, 344 insertions(+), 13 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-phy-samsung-usb2-exynos7420-hsic-b26c033fe52a

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

