From: "Fardin K." <fardin.koochaki@gmail.com>
Date: Thu, 17 Dec 2026 01:44:40 +0100
Subject: [PATCH] HID: hid-appletb-bl: fix out-of-bounds read with negative
 brightness
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-b4-appletb-bl-negbright-v1-1-031b16862de0@gmail.com>
X-B4-Tracking: v=1; b=H4sIAHgwI2sC/yXMQQqDMBBA0avIrDtgoih4ldJFZhzjiKQhSUtBv
 Htju3yL/w/IklQyTM0BSd6a9RkqzK0BXl3wgjpXg23tYKwZkXp0Me5SCGnHIJ6S+rUg99Yt3dC
 xGIZaxySLfn7n++Pv/KJNuFw7OM8vHbKlNnsAAAA=
X-Change-ID: 20261217-b4-appletb-bl-negbright-c42af363ce1c
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>, 
 Aditya Garg <aditya.garg@linux.dev>
Cc: linux-input@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, "Fardin K." <fardin.koochaki@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797468302; l=1941;
 i=fardin.koochaki@gmail.com; s=20261217; h=from:subject:message-id;
 bh=jGrAc404Rdu4cyd3oWgpP+yhSYZ4UZu8R9oIS0WOsQg=;
 b=0N+qWsQK8H1A560kIBKqMmwy5WPRQ28Jlq6awdlA4A1rUdiuvy0LZaPx0R5EjhZ32DsmkDbEC
 FzsMt8hfY/cCfD/2yFrTKAGsr09UULKfxP36i6bDWpRELn/BGfly6V1
X-Developer-Key: i=fardin.koochaki@gmail.com; a=ed25519;
 pk=MKTHlVnYM+9svtEiZI2LLPZ0RyoZ8K7OpfNe/XjjcKA=
X-Endpoint-Received: by B4 Relay for fardin.koochaki@gmail.com/20261217 with auth_id=1902
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The "brightness" module parameter is a signed int, and probe uses it as
an index into appletb_bl_brightness_map[]. Only the upper bound is
checked, so loading the module with a negative value, e.g.
brightness=-1, reads before the start of the array and sends whatever
byte is found there to the device as the default brightness.

The index was introduced by the commit in the Fixes tag below. Before
it, the value was only compared against 0 and 1 and never used as an
index, so out-of-range values were harmless.

Clamp the index to the bounds of the array, deriving the upper bound
from ARRAY_SIZE() instead of hard-coding 2. Negative values now select
the nearest valid level (off), just as values above 2 already select
full brightness.

Fixes: a4fa2e6bfe6b ("HID: hid-appletb-bl: use appletb_bl_brightness_map instead of magic numbers to set default brightness")
Cc: stable@vger.kernel.org
Signed-off-by: Fardin K. <fardin.koochaki@gmail.com>
---
 drivers/hid/hid-appletb-bl.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/hid/hid-appletb-bl.c b/drivers/hid/hid-appletb-bl.c
index bad2aead8780..19de2690ff8c 100644
--- a/drivers/hid/hid-appletb-bl.c
+++ b/drivers/hid/hid-appletb-bl.c
@@ -142,7 +142,8 @@ static int appletb_bl_probe(struct hid_device *hdev, const struct hid_device_id
 	bl->brightness_field = brightness_field;
 
 	ret = appletb_bl_set_brightness(bl,
-		appletb_bl_brightness_map[(appletb_bl_def_brightness > 2) ? 2 : appletb_bl_def_brightness]);
+		appletb_bl_brightness_map[clamp_t(int, appletb_bl_def_brightness, 0,
+					  ARRAY_SIZE(appletb_bl_brightness_map) - 1)]);
 
 	if (ret) {
 		dev_err_probe(dev, ret, "Failed to set default touch bar brightness to %d\n",

---
base-commit: 9843ef699fc675e79a469bef1298a6bd8bb437ae
change-id: 20261217-b4-appletb-bl-negbright-c42af363ce1c

Best regards,
--  
Fardin K. <fardin.koochaki@gmail.com>

