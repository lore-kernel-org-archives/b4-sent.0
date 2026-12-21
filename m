From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH v3 0/2] power: supply: Add Maxim MAX77843 wired charger
 support
Date: Mon, 21 Dec 2026 13:27:36 +0000
Message-Id: <20261221-power-supply-max77843-charger-v3-0-eb4a87daa112@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/5XPTW7DIBAF4KtYrEvFn4Fm1XtUXQwwdqji2AXbT
 RT57p04XXTZLh96+uZxYxVLxsoOzY0VXHPN45mCfmpYPMK5R54TZaaEslIpwafxCwuvyzSdrny
 Ai3PeaE7d0tO7B4lRArTBS0bGVLDLl91/e3/kuoQPjPMd/WkU/Fzo8PyosQAVeRyHIc+HRkQVo
 kPnOg+GFrTJJtAOhPGUOnQpmYDKsLt+zHUey3X/zCp37I+7V8kFty+awGhN6/VrP0A+PdOMXV7
 VvzRFWvIGUHthI6Tf2rZt3wF9MTh2AQAA
X-Change-ID: 20261220-power-supply-max77843-charger-8a1ec1aa5b81
To: cw00.choi@samsung.com, krzk@kernel.org, lee@kernel.org, sre@kernel.org
Cc: mfd@lists.linux.dev, linux-pm@vger.kernel.org, 
 linux-samsung-soc@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797859656; l=1633;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=zxXSgeF+N/FcFYUiwwpxTIFfRl33eZxABGQPvjTMx+A=;
 b=n/FAaAS9JGn2WCqp/ARjEXYUuUTFNiznInAb0WMMT8a/hOp5oOSA09rVE8FGXkFk3YzZqDktG
 9E6PBDLhn2FAX4TZO53QX0TSqXwrztEvjbg4fET+WTUx3y06+mVanj5
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Report wired input and battery state using the PMIC charger regmap.
No DT changes are needed. On existing boards, loading the new driver
also enables status polling every five seconds while awake. It never
writes the shared registers or acknowledges interrupts.

Changes in v3
- Drop the proposed DT child. Match the charger by platform name,
  use the parent firmware node and provide a platform module alias.
- Remove the redundant OF and device table includes.
- Link to v2: https://lore.kernel.org/r/20261220-power-supply-max77843-charger-v2-0-d84ae3806cad@gmail.com

Changes in v2
- Ignore self-supplied VBUS in OTG mode.
- Poll the OTG state as well as the input and battery status registers
  and discard incomplete samples on read failure.
- Link to v1: https://lore.kernel.org/r/20261220-power-supply-max77843-charger-v1-0-693fe7c64583@gmail.com

OpenAI Codex (GPT-6) assisted with review, code, commit messages and
local validation. These revisions have not been tested on hardware.

---
Jiang Tianyou (2):
      mfd: max77843: Register the charger by platform name
      power: supply: max77843: Report wired charger state

 drivers/mfd/max77843.c                  |   1 -
 drivers/power/supply/Kconfig            |  11 +
 drivers/power/supply/Makefile           |   1 +
 drivers/power/supply/max77843-charger.c | 418 ++++++++++++++++++++++++++++++++
 4 files changed, 430 insertions(+), 1 deletion(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-power-supply-max77843-charger-8a1ec1aa5b81

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

