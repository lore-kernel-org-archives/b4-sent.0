From: Suyuan Wang <shyckless@gmail.com>
Date: Thu, 10 Dec 2026 12:42:41 +0000
Subject: [PATCH 2/2] iio: light: us5182d: Disable runtime PM if
 iio_device_register() fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-iio-light-rpm-v1-2-db850400d4e0@gmail.com>
References: <20261210-iio-light-rpm-v1-0-db850400d4e0@gmail.com>
In-Reply-To: <20261210-iio-light-rpm-v1-0-db850400d4e0@gmail.com>
To: jic23@kernel.org
Cc: sozdayvek@gmail.com, dlechner@baylibre.com, andy@kernel.org, 
 nuno.sa@analog.com, linux-kernel@vger.kernel.org, linux-iio@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796906560; l=1476;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=4FHeCyqhogeytiuI04Ov2CFHtnlXFIEKAWMzNg5UxDk=;
 b=Qo3//ygbkTIFJZXfMAjRD8fK9zKoievs68cxBeqUr9/TvVWUdtJxcjJn52to8MQEiUA6M3vb8
 Y0DBYzXOmN5DjfnU41TNis642RajbUh+7eIVBXuYJkimLBH5ollsQFj
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

us5182d_probe() enables runtime PM (and may mark the device active)
right before iio_device_register(). If the registration fails, the
error path only shuts the chip down and leaves runtime PM enabled. A
subsequent probe can either warn about an unbalanced
pm_runtime_enable() or, with default_continuous set, fail earlier when
pm_runtime_set_active() returns -EAGAIN.

Disable runtime PM and set the device suspended on this error path, in
the same order as us5182d_remove().

Found with a static analysis tool and checked by hand.

Fixes: f0e5f57d3ac2 ("iio: light: us8152d: Add power management support")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 drivers/iio/light/us5182d.c | 5 ++++-
 1 file changed, 4 insertions(+), 1 deletion(-)

diff --git a/drivers/iio/light/us5182d.c b/drivers/iio/light/us5182d.c
index b269f5622cb2..62b13c290f0e 100644
--- a/drivers/iio/light/us5182d.c
+++ b/drivers/iio/light/us5182d.c
@@ -874,10 +874,13 @@ static int us5182d_probe(struct i2c_client *client)
 
 	ret = iio_device_register(indio_dev);
 	if (ret < 0)
-		goto out_err;
+		goto out_pm_disable;
 
 	return 0;
 
+out_pm_disable:
+	pm_runtime_disable(&client->dev);
+	pm_runtime_set_suspended(&client->dev);
 out_err:
 	us5182d_shutdown_en(data, US5182D_CFG0_SHUTDOWN_EN);
 	return ret;

-- 
2.34.1

