From: Tom Song <cucumber@salad.best>
Date: Fri, 18 Dec 2026 16:58:24 +0800
Subject: [PATCH] platform/x86/amd/pmc: Enable need_suspend_delay for
 MECHREVO GM5HG7A
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-amd-pmc-gm5hg7a-v1-1-2a367118e419@salad.best>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBA0avIrDuQBI3iVUoXYzLGKcRKoqUg3
 t1ol2/x/w6Zk3CGvtoh8VeyfOYC/ajATTQHRvHFYJSx2ugOKXpcosMQmym0hGPtrSPlrWoJSrU
 kHuV3H5+vv/M2vNmt1waO4wQrwnMocwAAAA==
X-Change-ID: 20261218-amd-pmc-gm5hg7a-f4d6ca0d607a
To: Shyam Sundar S K <Shyam-sundar.S-k@amd.com>, 
 Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: platform-driver-x86@vger.kernel.org, 
 Mario Limonciello <mario.limonciello@amd.com>, 
 Qingfei Meng <mqf080@gmail.com>, stable@vger.kernel.org, 
 Tom Song <cucumber@salad.best>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797584353; l=2056;
 i=cucumber@salad.best; s=20261214; h=from:subject:message-id;
 bh=ljeYIg6TU0l2yvxwSE57dPQPSs3ixSoCeTLHY6S9ai4=;
 b=xcmTuEhqMQ0T5Z/Mj7jHH/wDi3GXTFPOvoiuKGYxwD4AnEhV5LetdOl2XludftUoWYHLTrVit
 sIpSKiii6PbDrHBBO4GDDpeweqgLfrTFF9mgl9rOgF4GMrg5lc3URkV
X-Developer-Key: i=cucumber@salad.best; a=ed25519;
 pk=wmL+1yTeHzEssrS8V/vcw2BjIcXQd2bphy2nHlK8c6I=
X-Endpoint-Received: by B4 Relay for cucumber@salad.best/20261214 with auth_id=1872
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MECHREVO Yilong15Pro Series GM5HG7A laptop suffers from an
unresponsive internal PS/2 keyboard after resuming from s2idle,
reporting `atkbd serio0: Failed to enable keyboard on isa0060/serio0`
and `Spurious ACK`.

This model already has an entry in `fwbug_list` using
`quirk_spurious_8042` to avoid spurious IRQ1 wakeups. Combine
`spurious_8042` and `need_suspend_delay` into a new quirk entry
`quirk_spurious_8042_need_suspend_delay` and switch this laptop to it.

Tested with `amd_pmc.delay_suspend=1` on both BIOS N.1.09MRO19
(Arch Linux 7.3.8) and BIOS N.1.10MRO28 (Fedora 7.3.8) after cold
EC power resets.

Reported-by: Qingfei Meng <mqf080@gmail.com>
Closes: https://lore.kernel.org/all/f8889b684bd17ba939427d1b83861850@gmail.com/
Cc: stable@vger.kernel.org
Signed-off-by: Tom Song <cucumber@salad.best>
---
 drivers/platform/x86/amd/pmc/pmc-quirks.c | 7 ++++++-
 1 file changed, 6 insertions(+), 1 deletion(-)

diff --git a/drivers/platform/x86/amd/pmc/pmc-quirks.c b/drivers/platform/x86/amd/pmc/pmc-quirks.c
index 26a9388319af..24aa3e085ee7 100644
--- a/drivers/platform/x86/amd/pmc/pmc-quirks.c
+++ b/drivers/platform/x86/amd/pmc/pmc-quirks.c
@@ -38,6 +38,11 @@ static struct quirk_entry quirk_s2idle_need_suspend_delay = {
 	.need_suspend_delay = true,
 };
 
+static struct quirk_entry quirk_spurious_8042_need_suspend_delay = {
+	.spurious_8042 = true,
+	.need_suspend_delay = true,
+};
+
 static const struct dmi_system_id fwbug_list[] = {
 	{
 		.ident = "L14 Gen2 AMD",
@@ -368,7 +373,7 @@ static const struct dmi_system_id fwbug_list[] = {
 	},
 	{
 		.ident = "MECHREVO Yilong15Pro Series GM5HG7A",
-		.driver_data = &quirk_spurious_8042,
+		.driver_data = &quirk_spurious_8042_need_suspend_delay,
 		.matches = {
 			DMI_MATCH(DMI_SYS_VENDOR, "MECHREVO"),
 			DMI_MATCH(DMI_PRODUCT_NAME, "Yilong15Pro Series GM5HG7A"),

---
base-commit: 4ec6bc80cce1534fe02ad10f031a47952b7affa7
change-id: 20261218-amd-pmc-gm5hg7a-f4d6ca0d607a

Best regards,
--  
Tom Song <cucumber@salad.best>

