From: Aurelie Fontaine <aurelie.fontaine@tdk.com>
Date: Mon, 07 Dec 2026 15:17:12 +0100
Subject: [PATCH 4/6] iio: magnetometer: add PM suspend
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-iio-mag-ict1531x-v1-4-e64942d73e49@tdk.com>
References: <20261207-iio-mag-ict1531x-v1-0-e64942d73e49@tdk.com>
In-Reply-To: <20261207-iio-mag-ict1531x-v1-0-e64942d73e49@tdk.com>
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Aurelie Fontaine <aurelie.fontaine@tdk.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796653037; l=1507;
 i=aurelie.fontaine@tdk.com; s=20261207; h=from:subject:message-id;
 bh=bf7SHGp4el71C/xwiNzJJthHh+Mw5NhgZLM7PdCBPuM=;
 b=pLiym3l8SLc6SpyeOxnR1avcaxouZKluaBTydE6qDhyiAAHb06RKlyV8+nbqrlojvUPd1XP5M
 gfDUf7D2p9oB9RImpIKYAbgm1RbI/hPG7nNJ4aqeh9UjEHeqItxhVmx
X-Developer-Key: i=aurelie.fontaine@tdk.com; a=ed25519;
 pk=pv0WyxZm5hYkO8AL1UtIgOYL7E6rg8MOBfqHD+5ItyM=
X-Endpoint-Received: by B4 Relay for aurelie.fontaine@tdk.com/20261207 with auth_id=1776
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add suspend and resume for power management.

Signed-off-by: Aurelie Fontaine <aurelie.fontaine@tdk.com>
---
 drivers/iio/magnetometer/ict1531x.c | 25 +++++++++++++++++++++++++
 1 file changed, 25 insertions(+)

diff --git a/drivers/iio/magnetometer/ict1531x.c b/drivers/iio/magnetometer/ict1531x.c
index 82379cd8135c..d51d99f3db6b 100644
--- a/drivers/iio/magnetometer/ict1531x.c
+++ b/drivers/iio/magnetometer/ict1531x.c
@@ -550,6 +550,30 @@ static void ict1531x_remove(struct i2c_client *client)
 		iio_sw_trigger_destroy(st->sw_trig);
 }
 
+static int ict1531x_suspend(struct device *dev)
+{
+	struct iio_dev *indio_dev = i2c_get_clientdata(to_i2c_client(dev));
+	int ret = 0;
+
+	if (iio_buffer_enabled(indio_dev))
+		ret = ict1531x_disable_buffer(indio_dev);
+
+	return ret;
+}
+
+static int ict1531x_resume(struct device *dev)
+{
+	struct iio_dev *indio_dev = i2c_get_clientdata(to_i2c_client(dev));
+	int ret = 0;
+
+	if (iio_buffer_enabled(indio_dev))
+		ret = ict1531x_enable_buffer(indio_dev);
+
+	return ret;
+}
+
+DEFINE_SIMPLE_DEV_PM_OPS(ict1531x_pm, ict1531x_suspend, ict1531x_resume);
+
 static const struct i2c_device_id ict1531x_ids[] = {
 	{ "ict15312" },
 	{ "ict15318" },
@@ -568,6 +592,7 @@ static struct i2c_driver ict1531x_driver = {
 	.driver = {
 		.name = "ict1531x",
 		.of_match_table = of_match_ptr(ict1531x_of_matches),
+		.pm = pm_ptr(&ict1531x_pm),
 	},
 	.id_table = ict1531x_ids,
 	.probe = ict1531x_probe,

-- 
2.34.1

