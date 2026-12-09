From: Ian Dempsey <i@ijd.io>
Date: Wed, 09 Dec 2026 01:15:42 -0800
Subject: [PATCH v2] drm: panel-orientation-quirks: Add Chuwi MiniBook X
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-minibook-x-v2-v2-1-6b7a1a93b69c@ijd.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyjHQUlJIzE
 vPSU3UzU4B8JSMDIzNDIwNL3dzMvMyk/Pxs3QrdMiNdY8tEI0OLJENjc0MLJaCegqLUtMwKsHn
 RsRB+cWlSVmpyCcgQpdpaAJtMHRBxAAAA
X-Change-ID: 20261209-minibook-x-v2-39a218b13718
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>
Cc: David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Hans de Goede <hansg@kernel.org>, 
 Ibrahim Burak Yorulmaz <iburaky.dev@gmail.com>, 
 dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Ian Dempsey <i@ijd.io>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796807741; l=2053;
 i=i@ijd.io; s=20261209; h=from:subject:message-id;
 bh=liYCIVT3J3j662+aLOmdBviBlTzBaMGA46jmIHPizf0=;
 b=K2CYF/bRVHlTZNLst3TNWLOAfuUUjX261YtFDkblt/JlYHt3YA2NJfWeqLCCGrKfA6+ljikVN
 9O8Gc9j7+8YCcBQILpt1rsGGBelIj7toeLmrdMNFltqVqhA9UYuOwt2
X-Developer-Key: i=i@ijd.io; a=ed25519;
 pk=59PwwNIHL2gReUEzF0nszVmEC9EPlp+2S5qVnhY+RgE=
X-Endpoint-Received: by B4 Relay for i@ijd.io/20261209 with auth_id=1810
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Ibrahim Burak Yorulmaz <iburaky.dev@gmail.com>

The Chuwi MiniBook X (CWI558) uses a tablet screen which is oriented
incorrectly by default. This adds a DMI quirk to rotate the panel into
the correct orientation.

The match also covers the MiniBook X U300 (2026), which reports the
same DMI product name and uses the same 1200x1920 portrait panel,
mounted the same way.

Signed-off-by: Ibrahim Burak Yorulmaz <iburaky.dev@gmail.com>
Cc: stable@vger.kernel.org
Tested-by: Ian Dempsey <i@ijd.io> # MiniBook X U300
Signed-off-by: Ian Dempsey <i@ijd.io>
---
v2:
- Use the drm: panel-orientation-quirks: subject prefix (v1 used
  platform/x86:).
- Mention that the match also covers the MiniBook X U300, and add a
  Tested-by from that model: on 7.3.7 with this patch and no video= or
  fbcon= parameters, DSI-1 reports "panel orientation: Right Side Up"
  and the console and desktop come up upright.
- Add Cc: stable.
- Resent on Ibrahim's behalf, with his authorship kept.

v1: https://lore.kernel.org/all/20250708004739.9792-1-iburaky.dev@gmail.com/
---
 drivers/gpu/drm/drm_panel_orientation_quirks.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/drivers/gpu/drm/drm_panel_orientation_quirks.c b/drivers/gpu/drm/drm_panel_orientation_quirks.c
index 813a204cd..1b30f6669 100644
--- a/drivers/gpu/drm/drm_panel_orientation_quirks.c
+++ b/drivers/gpu/drm/drm_panel_orientation_quirks.c
@@ -283,6 +283,12 @@ static const struct dmi_system_id orientation_data[] = {
 		  DMI_EXACT_MATCH(DMI_PRODUCT_NAME, "Hi10 pro tablet"),
 		},
 		.driver_data = (void *)&lcd1200x1920_rightside_up,
+	}, {	/* Chuwi MiniBook X (CWI558) */
+		.matches = {
+		  DMI_MATCH(DMI_SYS_VENDOR, "CHUWI"),
+		  DMI_EXACT_MATCH(DMI_PRODUCT_NAME, "MiniBook X"),
+		},
+		.driver_data = (void *)&lcd1200x1920_rightside_up,
 	}, {	/* Dynabook K50 */
 		.matches = {
 		  DMI_EXACT_MATCH(DMI_SYS_VENDOR, "Dynabook Inc."),

---
base-commit: 19cc08c1a6a650f8e54c0461ff198be6448f425d
change-id: 20261209-minibook-x-v2-39a218b13718

Best regards,
--  
Ian Dempsey <i@ijd.io>

