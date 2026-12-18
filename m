From: Ishu Brar <patches@brar.si>
Subject: [PATCH v3 0/2] clk: qcom: Add SM7250 display clock controller
Date: Fri, 18 Dec 2026 20:36:30 +0530
Message-Id: <20261218-dispcc-sm7250-v3-0-c0012a85e5d7@brar.si>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WOywrCMBBFf6VkbSSTPuPK/xAXTTqxI2hr0gal9
 N9Nq1AQXJ7hnntnYh4doWeHZGIOA3nq7hHSXcJMW98vyKmJzKSQBQiZ8oZ8bwz3t1LmgltMASE
 r80xYFp3eoaXn2nc6f9iP+opmWEq+CYePMQ4NW6wlP3TutX4RYLn+GwzABRelbtBqpSoBR+1qt
 /fElp4gN1dC8evK6BqESmlVqLyuNnee5zehFZ1GCwEAAA==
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
 Danila Tikhonov <danila@mainlining.org>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797606404; l=2009;
 i=patches@brar.si; h=from:subject:message-id;
 bh=Z+BRrjo6zNraZGVELOwRKYXNg+ujnlnYdKL0Rx3tjKo=;
 b=YYDU6VssCpoISg0coSpCPlp12tHBlhW1rXzLNfItQt2at/LCX8ACbEngmuVIX7mluq07c2S9Q
 he7fQ6ondIJCuzfUYWPLJoESXwhWjUZe7ikEeGnoIis+iqRemcLtPeB
X-Developer-Key: i=patches@brar.si; a=ed25519;
 pk=Ds+E23E3ntzjPzuBDyVRkOouclcNI5k75R+N42yJtCk=
X-Endpoint-Received: by B4 Relay for patches@brar.si/default with auth_id=1189
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the display clock controller (DISPCC) of the Qualcomm SM7250 SoC
(Snapdragon 765/765G/768G) to the SM7150 schema. It has the same input
clocks, power domain and clock, reset and GDSC indices as SM7150, so
the existing header is reused.

The two are not compatible: SM7250 has a Lucid PLL where SM7150 has a
Fabia PLL, with a different register layout and rate, so it gets its
own compatible.

Tested on a OnePlus Nord with next-20261215: the DSI panel works and
five DPMS off/on cycles leave no clock stuck. DisplayPort and the second
DSI link are untested (the board has neither).

Signed-off-by: Ishu Brar <patches@brar.si>
---
Changes in v3:
- Patch 1: reword commit message, register layout is not same as
  SM7150, PLL differs (Krzysztof)
- Patch 2: fix list of differences from SM7150 in commit message
  (sashiko-bot)
- Collect Reviewed-by from Krzysztof
- Link to v2: https://patch.msgid.link/20261216-dispcc-sm7250-v2-0-ce189b9695a8@brar.si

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

