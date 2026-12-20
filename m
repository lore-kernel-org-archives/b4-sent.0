From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH v2 0/2] regulator: Add Samsung S2MPB02 PMIC regulator
 support
Date: Sun, 20 Dec 2026 14:54:29 +0000
Message-Id: <20261220-regulator-s2mpb02-v2-0-cc370e902cb4@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32PS47CMBBErxL1ejxqN04MrOYeIxb+tINHhICdR
 KAodx8nsGb5pOpX1TNkTpEzHKsZEk8xx/5agL4qcGdzbVlEXxgIqZFEKBK348UMfRKZuptFEhI
 VO3SyQRug3N0Sh/jYnL+nF+fR/rEbVtE7kfg+lrLhFQNrMgvXd10cjhU6sk6z1mFvVGmtfePNT
 htU+0KBtffKMilY7eeYy5jn9sAkN9mHrZMUKGpZH3aIfGiC+Wk7Ey/fpRpOy7L8A8Z/wyUQAQA
 A
X-Change-ID: 20261220-regulator-s2mpb02-104ec0c160bf
To: lgirdwood@gmail.com, krzk+dt@kernel.org, lee@kernel.org, 
 robh@kernel.org, conor+dt@kernel.org, broonie@kernel.org, 
 andre.draszik@linaro.org
Cc: linux-kernel@vger.kernel.org, mfd@lists.linux.dev, 
 linux-samsung-soc@vger.kernel.org, linux-leds@vger.kernel.org, 
 devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797778469; l=1296;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=g/t9GAZU3D0vKDewnrbGyVpDtmOV8dImK9eqaI2OF18=;
 b=QwdQLnPopT+N3mXVzA2BE0SlwfoUv+Hicu+fZWCWfcGjV4bAQFSbqdl7F8gVWDSB7iXhYmmHr
 hFFwITKmACSBFE/P763qAdMVqBhRkDkEg9suqb4bilz/AC+rMR5nWOX
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the companion PMIC and add support for two buck converters
and eighteen LDOs. The regulator driver preserves externally controlled
buck modes. BB1 and flash outputs are described for board integration
but are not controlled by this driver.

Changes in v2
- Put the shared PMIC binding in mfd/ and describe BB1, IRQ and LEDs.
- Use a named initializer for the I2C ID.
- Link to v1: https://lore.kernel.org/r/20261220-regulator-s2mpb02-v1-0-5159300e96fa@gmail.com

OpenAI Codex (GPT-6) assisted with review, code, commit messages and
local validation. These revisions have not been tested on hardware.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
Jiang Tianyou (2):
      dt-bindings: mfd: Describe Samsung S2MPB02
      regulator: Add support for Samsung S2MPB02

 .../devicetree/bindings/mfd/samsung,s2mpb02.yaml   | 113 ++++++++++
 drivers/regulator/Kconfig                          |  11 +
 drivers/regulator/Makefile                         |   1 +
 drivers/regulator/s2mpb02-regulator.c              | 230 +++++++++++++++++++++
 4 files changed, 355 insertions(+)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-regulator-s2mpb02-104ec0c160bf

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

