From: Ishu Brar <patches@brar.si>
Subject: [PATCH v2 0/2] clk: qcom: Add SM7250 display clock controller
Date: Wed, 16 Dec 2026 21:38:42 +0530
Message-Id: <20261216-dispcc-sm7250-v2-0-ce189b9695a8@brar.si>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WOTQ6CMBCFr0K6tqYtIOLKexgWtExlTAScKURDu
 LsFTVy5/F7e3ywYCIHFKZkFwYSMfRfB7BLh2rq7gsQmsjDKHLQyqWyQB+ck3wuTK+kh1aCzIs+
 UFzEzEHh8bn2X6sM82hu4sJZ8HQSPMQ6Fn61FDj29theTXtV/g5OWSqrCNuBtWR6VPluqac8oq
 mVZ3kWOlvnPAAAA
X-Change-ID: 20261023-dispcc-sm7250-fe31e147540f
To: Bjorn Andersson <andersson@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-clk@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 David Wronek <david@mainlining.org>, Jens Reidel <adrian@travitia.xyz>, 
 Taniya Das <taniya.das@oss.qualcomm.com>, Ishu Brar <patches@brar.si>, 
 Danila Tikhonov <danila@mainlining.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797437344; l=1732;
 i=patches@brar.si; h=from:subject:message-id;
 bh=358K9xD6k8iAFkizcu+OWVenwxIy3wDVRs/RLB+4xco=;
 b=B6EKJ+DlQEttF8sHqxfKEq1DUKrq/8Tf3RKU4Szng2D8DWBW0B0zReeMm+gEC/65OEy2LTz12
 ropfD8mQu33B637OoekzGbxEGPJR6K2o0QWFYR8Kbw+vUnRdHWNyH6s
X-Developer-Key: i=patches@brar.si; a=ed25519;
 pk=Ds+E23E3ntzjPzuBDyVRkOouclcNI5k75R+N42yJtCk=
X-Endpoint-Received: by B4 Relay for patches@brar.si/default with auth_id=1189
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the display clock controller of the Qualcomm SM7250 (Snapdragon
765/765G/768G). It provides the MDSS clocks, the MDSS GDSC and the core
reset.

The register layout matches SM7150, so the binding and header are
shared and the driver is derived from dispcc-sm7150. The differences
are the Lucid PLL and the AHB, MDP and rotator clocks, which take GPLL0
from the GCC. PLL settings and frequency tables were checked against
the downstream driver.

Tested on a OnePlus Nord with next-20261215: the DSI panel works and
five DPMS off/on cycles leave no clock stuck. DisplayPort and the second
DSI link are untested (the board has neither).

Signed-off-by: Ishu Brar <patches@brar.si>
---
Changes in v2:
- Add qcom,sm7250-dispcc to the SM7150 DISPCC schema and reuse its header,
  instead of adding a copy of both (sashiko-bot)
- Set CLK_SET_RATE_PARENT on dispcc_mdss_byte0_intf_clk, like byte1 and the
  other SoCs (sashiko-bot)
- Rebase on the qcom for-next branch, the GCC dependency is applied
- Link to v1: https://patch.msgid.link/20261023-dispcc-sm7250-v1-0-07bdefb99801@brar.si

---
Ishu Brar (2):
      dt-bindings: clock: qcom,sm7150-dispcc: Add SM7250
      clk: qcom: Add SM7250 display clock controller driver

 .../bindings/clock/qcom,sm7150-dispcc.yaml         |    9 +-
 drivers/clk/qcom/Kconfig                           |   10 +
 drivers/clk/qcom/Makefile                          |    1 +
 drivers/clk/qcom/dispcc-sm7250.c                   | 1018 ++++++++++++++++++++
 4 files changed, 1035 insertions(+), 3 deletions(-)
---
base-commit: fe13a9e3e62e03e2d6daa2754c77a6377b1b12da
change-id: 20261023-dispcc-sm7250-fe31e147540f

Best regards,
--  
Ishu Brar <patches@brar.si>

