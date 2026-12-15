From: Minase Ray <nemu1.2500.o.o@gmail.com>
Date: Tue, 15 Dec 2026 21:48:06 +0900
Subject: [PATCH] hwmon: (max6639) Fix NULL pointer dereference in
 suspend/resume
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-hwmon-max6639-suspend-v1-1-a5c282e3a844@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBA0avIrDtgxhpsr1K6iGbUEYyS0SqId
 29al2/x/wHKUVjhmR0Q+SMqU0gwtwya3oWOUXwyUE7WkCmx38Yp4Oh2a4sH6qozB49Evsq55Nr
 dW0jtHLmV/f99vS/rWg/cLL8ZnOcXjPJmXnkAAAA=
X-Change-ID: 20261215-hwmon-max6639-suspend-22d80e5eba4f
To: Guenter Roeck <linux@roeck-us.net>
Cc: linux-hwmon@vger.kernel.org, stable@vger.kernel.org, 
 Minase Ray <nemu1.2500.o.o@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797338885; l=1376;
 i=nemu1.2500.o.o@gmail.com; s=20261215; h=from:subject:message-id;
 bh=jdObE/Alln+k8fmEE+RR8YT+LTV3z7dSV5T65e73Z/o=;
 b=6G6XiWSZ+AhSWX7xB0h/Dl5mH1Ac9p5eMVQ/C231k4FT6A0jj9rwr78DZK6MjcUAfiqPrQK45
 4MJ+5pU5XAjDfnZE+NwRJhqYTp20QBxY8MiA0LyR9NgfkaK+J4W/jtr
X-Developer-Key: i=nemu1.2500.o.o@gmail.com; a=ed25519;
 pk=9wd0CUTSeF6wZ8XfZxKudI3ko8o+Fe2XFmlv3pc3Q4M=
X-Endpoint-Received: by B4 Relay for nemu1.2500.o.o@gmail.com/20261215 with auth_id=1884
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The suspend and resume callbacks get their data from the driver data of
the I2C client, but the driver never sets it. Registering the hwmon
device only sets the driver data of the hwmon class device. Both
callbacks therefore dereference a NULL pointer.

Set the client data in probe.

Found by code inspection with the help of Claude Code, which also
drafted the fix and this message.
The Sashiko AI review had reported the same problem before.

Fixes: 4e2271ea2751 ("hwmon: (max6639) Add regulator support")
Cc: stable@vger.kernel.org
Link: https://lore.kernel.org/r/20260905134840.424E51F00A3D@smtp.kernel.org
Signed-off-by: Minase Ray <nemu1.2500.o.o@gmail.com>
---
 drivers/hwmon/max6639.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/hwmon/max6639.c b/drivers/hwmon/max6639.c
index 9858ac2d2..a32e0722b 100644
--- a/drivers/hwmon/max6639.c
+++ b/drivers/hwmon/max6639.c
@@ -710,6 +710,8 @@ static int max6639_probe(struct i2c_client *client)
 	if (!data)
 		return -ENOMEM;
 
+	i2c_set_clientdata(client, data);
+
 	data->regmap = devm_regmap_init_i2c(client, &max6639_regmap_config);
 	if (IS_ERR(data->regmap))
 		return dev_err_probe(dev,

---
base-commit: 18bc3012f24ca15c0650f707cbaf55e49d3d64f8
change-id: 20261215-hwmon-max6639-suspend-22d80e5eba4f

Best regards,
--  
Minase Ray <nemu1.2500.o.o@gmail.com>

