From: Anatoliy Oleinikov <admin@wizle.tech>
Date: Wed, 02 Dec 2026 16:15:46 +0300
Subject: [PATCH v2 1/2] i2c: i2c-gpio: Release a shared SCL before it can
 be requested again
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-i2c-gpio-shared-sda-v2-1-7b6afaa5ab2a@wizle.tech>
References: <20261202-i2c-gpio-shared-sda-v2-0-7b6afaa5ab2a@wizle.tech>
In-Reply-To: <20261202-i2c-gpio-shared-sda-v2-0-7b6afaa5ab2a@wizle.tech>
To: Andi Shyti <andi.shyti@kernel.org>, linux-i2c@vger.kernel.org
Cc: Wolfram Sang <wsa+renesas@sang-engineering.com>, 
 Markus Stockhausen <markus.stockhausen@gmx.de>, 
 Linus Walleij <linusw@kernel.org>, Bartosz Golaszewski <brgl@kernel.org>, 
 linux-gpio@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Anatoliy Oleinikov <admin@wizle.tech>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796217382; l=1175;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=DEPfYrT6kCzNvfn5BFMXGLLvnOxoaN8cTb522V2iaEs=;
 b=4/u//tPuR3oGZqcXND5+PZNOGbWl5cCe9KU7yUjieMH4aiebAnQNuTacTDkdW5QL9gINOsIgd
 v7yuNav3OxRBQedenDYCZxkiM0pP+xXt7VacSzHhJ3wE1Yw9BO3JJ8A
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
Assisted-by: Claude:claude-opus-5-5
Signed-off-by: Anatoliy Oleinikov <admin@wizle.tech>
---
 drivers/i2c/busses/i2c-gpio.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/i2c/busses/i2c-gpio.c b/drivers/i2c/busses/i2c-gpio.c
index 56d6847cbf6d..552fcbb1eaed 100644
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
Git-157)

