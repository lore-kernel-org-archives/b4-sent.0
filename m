From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH 0/2] mfd: exynos-lpass: add Exynos7420 LPASS support
Date: Sun, 20 Dec 2026 09:05:24 +0000
Message-Id: <20261220-mfd-exynos-lpass-exynos7420-v1-0-76a3c0d303cf@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/y2Nyw6CMBBFf4XM2iYwFor8imHRx1Rr5GEHDIbw7
 1ZheXJvzlmBKQZiaLIVIr0Dh6FPUJwysHfd30gElxgwx6pAzEXnnaDl0w8snqNmPkDJtKEnlOW
 l0hZLSIYxkg/L335td+bZPMhOP+XxiPSaU3bab2A0k7BD14WpyXKLxipSytdapn7pKqfPSueyT
 uRJOSdNakK7bV8OSUxyywAAAA==
X-Change-ID: 20261220-mfd-exynos-lpass-exynos7420-2fe24596ac25
To: robh@kernel.org, peter.griffin@linaro.org, lee@kernel.org, 
 krzk+dt@kernel.org, s.nawrocki@samsung.com, conor+dt@kernel.org
Cc: mfd@lists.linux.dev, linux-samsung-soc@vger.kernel.org, 
 alim.akhtar@samsung.com, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797757525; l=1176;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=vCjxfOKf3PSN78ITcRZp7N/7KLnOucK6NhDOEV4d41A=;
 b=zntUqfeerSOFJgkZLUHigYi4F8nAGDiFslTWQa5L9V+8xBykD8eNRW6urCD4nOIucjZSj7bql
 +ChN6mUZPuODAlMBcIjEfKi4ZruVVPfmj84RSTErMq45RACtH8WR0vp
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Use separate LPASS clock sets, interrupt masks and reset order on
Exynos5433 and Exynos7420. The latter uses the DMAC and SRAMC bus
clocks. Its board description needs the new Exynos7 AUD SRAM gate
from the clock series. This is a runtime dependency only.

OpenAI Codex (GPT-6) assisted with a review of kernel conflicts,
matching, error paths and submission rules, then revised the code,
bindings and commit messages. Checks included git apply, checkpatch,
arm64 W=1 object builds and targeted DT schema validation. These
revisions have not been tested on hardware.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
Jiang Tianyou (2):
      dt-bindings: mfd: samsung,exynos5433-lpass: Describe Exynos7420
      mfd: exynos-lpass: Add Exynos7420 support

 .../bindings/mfd/samsung,exynos5433-lpass.yaml     |  58 +++++++--
 drivers/mfd/exynos-lpass.c                         | 132 +++++++++++++++------
 2 files changed, 145 insertions(+), 45 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-mfd-exynos-lpass-exynos7420-2fe24596ac25

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

