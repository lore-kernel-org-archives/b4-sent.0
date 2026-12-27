From: Aaron Kling <webgeek1234@gmail.com>
Subject: [PATCH v2 0/2] thermal: tegra: Add Tegra210B01 Support
Date: Sat, 26 Dec 2026 21:05:21 -0600
Message-Id: <20261226-t210b01-thermal-v2-0-83203ec6dd89@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/2XNTQqDMBBA4auEWZuSmWoirnqP4iKNow74RyLSI
 rl7qdtu3+J7JySOwgkadULkQ5KsCzSKCgVh9MvAWjpoFJAhaxyWeic0L4N6HznOftJEjm3oO6p
 cCYWCLXIv70t8toWCUdK+xs81OPBXLwsN1n/WgRq177Fype1q6++PYfYy3cI6Q5tz/gLmdnwmr
 gAAAA==
X-Change-ID: 20260714-t210b01-thermal-227e6cfd2574
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>
Cc: linux-pm@vger.kernel.org, linux-tegra@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Mikko Perttunen <mperttunen@nvidia.com>, 
 Aaron Kling <webgeek1234@gmail.com>, 
 Srikar Srimath Tirumala <srikars@nvidia.com>, 
 Eugene Vernik <crimsonslayer76@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798340722; l=841;
 i=webgeek1234@gmail.com; s=20250217; h=from:subject:message-id;
 bh=R9wI7TdvuEEngbeoyfO6hlc4NUP2bhfuKVpYPafbpKo=;
 b=4RBpuI/vkTYJhrSjjT5XWOxYj6KKUwak4uDNlI4Cc85BKx8Hj1ACmqlBBe1yBtQ63VRbh5zLY
 6OQNFJE/edfDtAP00rTo2bvU2Pmb8aBoaJvv3rdEBjCjdIfC9AuWWQ4
X-Developer-Key: i=webgeek1234@gmail.com; a=ed25519;
 pk=TQwd6q26txw7bkK7B8qtI/kcAohZc7bHHGSD7domdrU=
X-Endpoint-Received: by B4 Relay for webgeek1234@gmail.com/20250217 with auth_id=342
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

There are a few hardware differences compared to the original Tegra210.

---
Changes in v2:
- Fix missing detail in initial patch commit message
- Add patch to handle a mis-sized array on the new variant
- Link to v1: https://lore.kernel.org/r/20261018-t210b01-thermal-v1-1-af15746d86a3@gmail.com

---
Aaron Kling (2):
      thermal: tegra: Account for missing sensor types
      thermal: tegra: Add Tegra210B01 Support

 drivers/thermal/tegra/soctherm.c          |   6 +-
 drivers/thermal/tegra/soctherm.h          |   1 +
 drivers/thermal/tegra/tegra210-soctherm.c | 133 ++++++++++++++++++++++++++++++
 3 files changed, 139 insertions(+), 1 deletion(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20260714-t210b01-thermal-227e6cfd2574

Best regards,
-- 
Aaron Kling <webgeek1234@gmail.com>

