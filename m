From: Suyuan Wang <shyckless@gmail.com>
Date: Thu, 10 Dec 2026 12:42:40 +0000
Subject: [PATCH 1/2] iio: light: isl29028: Disable runtime PM if
 iio_device_register() fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-iio-light-rpm-v1-1-db850400d4e0@gmail.com>
References: <20261210-iio-light-rpm-v1-0-db850400d4e0@gmail.com>
In-Reply-To: <20261210-iio-light-rpm-v1-0-db850400d4e0@gmail.com>
To: jic23@kernel.org
Cc: sozdayvek@gmail.com, dlechner@baylibre.com, andy@kernel.org, 
 nuno.sa@analog.com, linux-kernel@vger.kernel.org, linux-iio@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796906560; l=1288;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=yXbokRJkoh4hvv0R4T6kLJN8enG7W15iky6HndvxGoQ=;
 b=o1nWYd2uu/liPbklX5Tci3rNAXXjFEjKCIZfJZVo8eTKn+Jv1tMOoDocN1Pz/v5JsPG65zCPq
 2VH6nisfWiWDWapWvowGZ8koqT3q9F3vsr30yUjIu/51vcH54dXYBi3
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

isl29028_probe() enables runtime PM right before
iio_device_register(). If the registration fails, probe returns the
error with runtime PM still enabled. The next probe of the device then
triggers an "Unbalanced pm_runtime_enable!" warning, and the driver core
does not reset the runtime PM state (autosuspend stays set) because
runtime PM is still enabled.

Disable runtime PM again on this error path, like isl29028_remove()
does.

Found with a static analysis tool and checked by hand.

Fixes: 2db5054ac28d ("staging: iio: isl29028: add runtime power management support")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 drivers/iio/light/isl29028.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/iio/light/isl29028.c b/drivers/iio/light/isl29028.c
index e481ac908fc1..51577ab35264 100644
--- a/drivers/iio/light/isl29028.c
+++ b/drivers/iio/light/isl29028.c
@@ -598,6 +598,7 @@ static int isl29028_probe(struct i2c_client *client)
 		dev_err(&client->dev,
 			"%s(): iio registration failed with error %d\n",
 			__func__, ret);
+		pm_runtime_disable(&client->dev);
 		return ret;
 	}
 

-- 
2.34.1

