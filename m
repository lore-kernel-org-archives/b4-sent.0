From: Erik Peterson <emcp@enser.io>
Date: Mon, 21 Dec 2026 08:11:00 +0000
Subject: [PATCH] drm/bridge: analogix-anx78xx: Use the device's own client
 for its page
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-anx78xx-own-client-v1-1-a72f151435a3@enser.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/zWOyw7CIBBFf6Vh7UT6iCX+iukCcCpjzGAAFdPw7
 4LG5bm5r01EDIRRHLtNBHxSJM8V+l0nrNN8QaBzZTHI4dAPvQIzgeY8q5zBvxjsjZATjJOZpRx
 HVHYVNXsPuFL+9p6WH8eHuaJNraw5jI4IJmi2rkkN94w5wX+pmRzF5MO7vSulfACoHIQSrQAAA
 A==
X-Change-ID: 20261218-b4-anx78xx-own-client-34b70033e8cf
To: Neil Armstrong <neil.armstrong@linaro.org>, 
 Dmitry Baryshkov <lumag@kernel.org>, 
 Luca Ceresoli <luca.ceresoli@bootlin.com>, Robert Foss <rfoss@kernel.org>, 
 Laurent Pinchart <Laurent.pinchart@ideasonboard.com>, 
 Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: dri-devel@lists.freedesktop.org, Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797840676; l=2819;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=JE6+rk0z203z1OimpZAzcsiGrDRg3ULDS2Ji8Xphhb0=;
 b=q66BXkHnCb6X0lB9DU5wpNAu4mdibSCom0fcxZ0wFVfBq6GLeW8t92x1wbnL0nb/0QIovW551
 OAz0xx4+pTFCOsEAwcx3SiTOEXR03BnqtPM9oY9RSRQDtkS9gIt/LXm
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver creates a dummy I2C client for each of the chip's five
register pages, including the page the device itself is bound at. That
address is already in use, so probe fails:

  i2c i2c-6: Failed to register i2c client dummy at 0x39 (-16)
  [drm:anx78xx_i2c_probe [analogix_anx78xx]] *ERROR* Failed to reserve I2C bus 72: -16

Use the device's own client for that page instead of a dummy one.
unregister_i2c_dummy_clients() already skips the NULL entry.

Tested on an Amazon Fire HD 7 (2014) with an ANX7818 at 0x39 (TX_P2):
the driver now probes.

Prepared with help from an AI coding assistant.

Fixes: 0647e7dd3f7a ("drm/bridge: Add Analogix anx78xx support")
Signed-off-by: Erik Peterson <emcp@enser.io>
---
Tested on an Amazon Fire HD 7 (2014, MT8135) running next-20261218 with
further MT8135 patches that are not posted yet. The kernel was started by
kexec from the vendor 3.10 kernel; a cold boot was not tested. Output
to a display was not tested either.
---
 drivers/gpu/drm/bridge/analogix/analogix-anx78xx.c | 26 +++++++++++++---------
 1 file changed, 15 insertions(+), 11 deletions(-)

diff --git a/drivers/gpu/drm/bridge/analogix/analogix-anx78xx.c b/drivers/gpu/drm/bridge/analogix/analogix-anx78xx.c
index 94f07a2317e1..f3d3b0cdb250 100644
--- a/drivers/gpu/drm/bridge/analogix/analogix-anx78xx.c
+++ b/drivers/gpu/drm/bridge/analogix/analogix-anx78xx.c
@@ -1235,19 +1235,23 @@ static int anx78xx_i2c_probe(struct i2c_client *client)
 	/* Map slave addresses of ANX7814 */
 	i2c_addresses = device_get_match_data(&client->dev);
 	for (i = 0; i < I2C_NUM_ADDRESSES; i++) {
-		struct i2c_client *i2c_dummy;
-
-		i2c_dummy = i2c_new_dummy_device(client->adapter,
-						 i2c_addresses[i] >> 1);
-		if (IS_ERR(i2c_dummy)) {
-			err = PTR_ERR(i2c_dummy);
-			DRM_ERROR("Failed to reserve I2C bus %02x: %d\n",
-				  i2c_addresses[i], err);
-			goto err_unregister_i2c;
+		struct i2c_client *i2c = client;
+
+		/* The device's own address needs no dummy client */
+		if (i2c_addresses[i] >> 1 != client->addr) {
+			i2c = i2c_new_dummy_device(client->adapter,
+						   i2c_addresses[i] >> 1);
+			if (IS_ERR(i2c)) {
+				err = PTR_ERR(i2c);
+				DRM_ERROR("Failed to reserve I2C bus %02x: %d\n",
+					  i2c_addresses[i], err);
+				goto err_unregister_i2c;
+			}
+
+			anx78xx->i2c_dummy[i] = i2c;
 		}
 
-		anx78xx->i2c_dummy[i] = i2c_dummy;
-		anx78xx->map[i] = devm_regmap_init_i2c(anx78xx->i2c_dummy[i],
+		anx78xx->map[i] = devm_regmap_init_i2c(i2c,
 						       &anx78xx_regmap_config);
 		if (IS_ERR(anx78xx->map[i])) {
 			err = PTR_ERR(anx78xx->map[i]);

---
base-commit: 1c7085b7b1c1af7a491a7c8275f02acb853e4045
change-id: 20261218-b4-anx78xx-own-client-34b70033e8cf

Best regards,
--  
Erik Peterson <emcp@enser.io>

