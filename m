From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH v2 0/2] power: supply: Add Maxim MAX77843 wired charger
 support
Date: Sun, 20 Dec 2026 14:54:21 +0000
Message-Id: <20261220-power-supply-max77843-charger-v2-0-d84ae3806cad@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42PQW6DMBBFr4JmXVe2MdjNqveoshjbA3EVArGBJ
 oq4eyekB+jyjb7e//OAQjlRgUP1gExrKmm8MOi3CsIJLz2JFJlBS90qraWYxh/KoizTdL6LAW/
 WOlMLzuae7w4VBYXYeKeAHVOmLt12/9fxxWXx3xTmp/Qvkem6cPH8ioHHQiKMw5DmQyWD9sGSt
 Z1Dwwua2EasLUrjmDqyMRpP2sDTfkplHvN9f2ZVu+yfu1clpGg/ahaG1jSu/uwHTOd3ngHHbdt
 +AWPHsxgoAQAA
X-Change-ID: 20261220-power-supply-max77843-charger-8a1ec1aa5b81
To: cw00.choi@samsung.com, sre@kernel.org, krzk@kernel.org, lee@kernel.org, 
 robh@kernel.org, conor+dt@kernel.org
Cc: linux-pm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org, mfd@lists.linux.dev, 
 linux-samsung-soc@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797778461; l=1346;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=xOLKRxYfes0ickYCB/N5lWmYWYG1tam94V+STFpSjH4=;
 b=q3oBGXvBuhLX3c19UuIhBH15raG8cjLAePJjF6vJCEjxsIVAVUiHNXmjBY8Jxz6N4rG1P7UrW
 KrZ7OxVKRQRC7fjW9uUX7ehmrCZgUSxlVpl2mQGIe7jIBwwSPA0CxFB
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Use the existing MFD charger regmap to report wired input and battery
state. The optional charger node keeps existing regulator-only board
descriptions working. The driver never writes the shared registers.

Changes in v2
- Ignore self-supplied VBUS in OTG mode.
- Poll the OTG state as well as the input and battery status registers
  and discard incomplete samples on read failure.
- Link to v1: https://lore.kernel.org/r/20261220-power-supply-max77843-charger-v1-0-693fe7c64583@gmail.com

OpenAI Codex (GPT-6) assisted with review, code, commit messages and
local validation. These revisions have not been tested on hardware.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
Jiang Tianyou (2):
      dt-bindings: mfd: maxim,max77843: Describe the charger child
      power: supply: max77843: Report wired charger state

 .../devicetree/bindings/mfd/maxim,max77843.yaml    |  18 +
 drivers/power/supply/Kconfig                       |  11 +
 drivers/power/supply/Makefile                      |   1 +
 drivers/power/supply/max77843-charger.c            | 430 +++++++++++++++++++++
 4 files changed, 460 insertions(+)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-power-supply-max77843-charger-8a1ec1aa5b81

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

