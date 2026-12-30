From: Anatoliy Oleinikov <admin@wizle.tech>
Date: Wed, 30 Dec 2026 18:43:35 +0000
Subject: [PATCH v3 1/2] i2c: i2c-gpio: Release a shared SCL before it can
 be requested again
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-i2c-gpio-shared-sda-v3-1-daf6f996f2c5@wizle.tech>
References: <20261230-i2c-gpio-shared-sda-v3-0-daf6f996f2c5@wizle.tech>
In-Reply-To: <20261230-i2c-gpio-shared-sda-v3-0-daf6f996f2c5@wizle.tech>
To: Wolfram Sang <wsa+renesas@sang-engineering.com>, 
 Andi Shyti <andi.shyti@kernel.org>, 
 Markus Stockhausen <markus.stockhausen@gmx.de>, 
 Bartosz Golaszewski <bartosz.golaszewski@oss.qualcomm.com>, 
 Linus Walleij <linusw@kernel.org>, Bartosz Golaszewski <brgl@kernel.org>
Cc: linux-i2c@vger.kernel.org, linux-gpio@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Anatoliy Oleinikov <admin@wizle.tech>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798658032; l=1209;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=YDrfJtSZ5jXN2Hduajbf89RM5rZ2zX2DooFPqbKcrmE=;
 b=lvsA/ARZ/wRZDHhpRYNCY1oSyB8PtTMY67W+rsEgQWigWnyjitaJFTLYOfAQvnho0kBXIoS2f
 mGdsIbqdZUBBNznWpRiZkiFn4eK1UK+dlyI2nr1tocC5/zlKCHQy16Y
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Releasing the last reference to a shared SCL removes it from the list
and drops the list lock before it releases the GPIO. An adapter sharing
the pin that probes in between finds no entry and requests the GPIO,
which is still held, so its probe fails with -EBUSY instead of deferring.

Release the GPIO while the list lock is still held.

Fixes: 645c3d7d07fa ("i2c: i2c-gpio: Enhance driver for buses with shared SCL")
Reviewed-by: Bartosz Golaszewski <bartosz.golaszewski@oss.qualcomm.com>
Signed-off-by: Anatoliy Oleinikov <admin@wizle.tech>
---
 drivers/i2c/busses/i2c-gpio.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/i2c/busses/i2c-gpio.c b/drivers/i2c/busses/i2c-gpio.c
index 9eb8865fc1d5..6cdc5fda1685 100644
--- a/drivers/i2c/busses/i2c-gpio.c
+++ b/drivers/i2c/busses/i2c-gpio.c
@@ -512,8 +512,9 @@ static void i2c_gpio_cleanup_scl(struct i2c_gpio_scl_data *scl)
 		return;
 
 	list_del(&scl->list);
-	mutex_unlock(&i2c_gpio_scl_list_lock);
+	/* An adapter that finds no entry requests the pin, so it must be free by then */
 	gpiod_put(scl->gpio);
+	mutex_unlock(&i2c_gpio_scl_list_lock);
 	i2c_gpio_free_scl(scl);
 }
 

-- 
2.47.3

