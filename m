From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH 0/2] power: supply: Add Maxim MAX77843 battery charger
 support
Date: Sun, 20 Dec 2026 09:10:55 +0000
Message-Id: <20261220-power-supply-max77843-charger-v1-0-693fe7c64583@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/y2OXQ7CIBAGr9LssyRAaSG9iunDAlvF2B+h1Zqmd
 xetj7OZzLcbJIqBEjTFBpGeIYVxyCBOBbgrDhdiwWcGyWUtpORsGl8UWVqm6f5mPa5aG1Wy7MZ
 LvhsU5ARiZY2A3JgidWH99c/twWmxN3LzN/o3Ij2WPDwfGlhMxNzY92FuCu6kdZq07gyq/EHla
 4+lRq5Mpo6098qSVNDu+wd8dgTpzQAAAA==
X-Change-ID: 20261220-power-supply-max77843-charger-8a1ec1aa5b81
To: lee@kernel.org, sre@kernel.org, conor+dt@kernel.org, 
 cw00.choi@samsung.com, robh@kernel.org, krzk@kernel.org
Cc: linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-samsung-soc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 mfd@lists.linux.dev
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797757855; l=1300;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=xWYtt1JTwkFf02FaPcykL1wmBuoTGPdr9MhvkfMDbkM=;
 b=2A/SW9xskBWwCmdCNHttHyT0+lUNTVHcjMGM2/S1giDqx9hhXnPUPu1atTUCQBOWNMpEy3Dwc
 FO02La93gP1DIv+dm6Vc9wy7HiIeQGs398YogR2g/IknONA0UWVHxWJ
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MAX77843 MFD already provides the charger regmap. These changes
add an optional charger child and a read-only wired power supply.
Boards without the child keep their existing behavior. Polling reports
status changes without modifying charger configuration or IRQ state.

OpenAI Codex (GPT-6) assisted with a review of kernel conflicts,
matching, error paths and submission rules, then revised the code,
bindings and commit messages. Checks included git apply, checkpatch,
arm64 W=1 object builds and targeted DT schema validation. These
revisions have not been tested on hardware.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
Jiang Tianyou (2):
      dt-bindings: mfd: maxim,max77843: Describe the charger child
      power: supply: max77843: Report wired charger state

 .../devicetree/bindings/mfd/maxim,max77843.yaml    |  18 +
 drivers/power/supply/Kconfig                       |  11 +
 drivers/power/supply/Makefile                      |   1 +
 drivers/power/supply/max77843-charger.c            | 390 +++++++++++++++++++++
 4 files changed, 420 insertions(+)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-power-supply-max77843-charger-8a1ec1aa5b81

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

