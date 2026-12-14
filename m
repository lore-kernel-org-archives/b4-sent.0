From: xbtom <cucumber@salad.best>
Date: Mon, 14 Dec 2026 17:36:03 +0800
Subject: [PATCH] Input: i8042 - add quirks for MECHREVO Yilong15Pro GM5HG7A
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-mechrevo-gm5hg7a-v1-1-edd2b6b1a1a2@salad.best>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDI0MT3dzU5Aygwnzd9FzTjHTzRF3LxDSDZCPT5KQkcyMloLaCotS0zAq
 wkdGxEH5xaVJWanIJyByl2loALlkWjXQAAAA=
X-Change-ID: 20261214-mechrevo-gm5hg7a-9af0c25cbb72
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>
Cc: linux-input@vger.kernel.org, stable@vger.kernel.org, 
 xbtom <cucumber@salad.best>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797240982; l=1624;
 i=cucumber@salad.best; s=20261214; h=from:subject:message-id;
 bh=tL1t+/VWWRj44xwzOBiya4eLc6Bl/kEi2EV+ANt1SxA=;
 b=jnPqbLpNxNAN8YBJSG0cqne/jWvh1x9+xV88nbdbyd0paeOELRpxAGe4DUyk/pABL0r4qS4HU
 AEB6xbAhzzEBBe+gLFKHLChTf3fQt6MTYSkxgE8/uTDJT1v/nVka6Dw
X-Developer-Key: i=cucumber@salad.best; a=ed25519;
 pk=wmL+1yTeHzEssrS8V/vcw2BjIcXQd2bphy2nHlK8c6I=
X-Endpoint-Received: by B4 Relay for cucumber@salad.best/20261214 with auth_id=1872
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MECHREVO Yilong15Pro Series GM5HG7A laptop (Tongfang GM5HGxx
chassis) experiences an unresponsive internal PS/2 keyboard after
resuming from s2idle suspend, reporting:

  atkbd serio0: Failed to deactivate keyboard on isa0060/serio0
  atkbd serio0: Failed to enable keyboard on isa0060/serio0

It is not matched by the existing "GMxHGxx" entry because its BIOS
reports "GM5HG7A" as DMI_BOARD_NAME. Testing showed that i8042.reset=1
alone is insufficient; all four quirks (NOMUX, RESET_ALWAYS, NOLOOP,
and NOPNP) are required to keep the keyboard working after resume.

Cc: stable@vger.kernel.org
Signed-off-by: xbtom <cucumber@salad.best>
---
 drivers/input/serio/i8042-acpipnpio.h | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/drivers/input/serio/i8042-acpipnpio.h b/drivers/input/serio/i8042-acpipnpio.h
index 1b1c5d4ac..6ac9e19bc 100644
--- a/drivers/input/serio/i8042-acpipnpio.h
+++ b/drivers/input/serio/i8042-acpipnpio.h
@@ -1183,6 +1183,13 @@ static const struct dmi_system_id i8042_dmi_quirk_table[] __initconst = {
 		.driver_data = (void *)(SERIO_QUIRK_NOMUX | SERIO_QUIRK_RESET_ALWAYS |
 					SERIO_QUIRK_NOLOOP | SERIO_QUIRK_NOPNP)
 	},
+	{
+		.matches = {
+			DMI_MATCH(DMI_BOARD_NAME, "GM5HG7A"),
+		},
+		.driver_data = (void *)(SERIO_QUIRK_NOMUX | SERIO_QUIRK_RESET_ALWAYS |
+					SERIO_QUIRK_NOLOOP | SERIO_QUIRK_NOPNP)
+	},
 	{
 		.matches = {
 			DMI_MATCH(DMI_BOARD_NAME, "XxHP4NAx"),

---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261214-mechrevo-gm5hg7a-9af0c25cbb72

Best regards,
--  
xbtom <cucumber@salad.best>

