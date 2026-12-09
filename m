From: He Xin <hexin@hexin.host>
Date: Wed, 09 Dec 2026 18:19:07 +0800
Subject: [PATCH v2 2/2] iio: accel: stk8ba50: use a local device pointer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-stk8ba50-mm-v2-2-15588f022d0b@hexin.host>
References: <20261209-stk8ba50-mm-v2-0-15588f022d0b@hexin.host>
In-Reply-To: <20261209-stk8ba50-mm-v2-0-15588f022d0b@hexin.host>
To: linux-iio@vger.kernel.org
Cc: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, He Xin <hexin@hexin.host>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796811562; l=3137;
 i=hexin@hexin.host; s=20261130; h=from:subject:message-id;
 bh=rml8hxSBpvzyzPsv9HkeTBAy6Y2IWtVXH3EVk2HBJpM=;
 b=JLwIr+A7sPJ7gFUK24FmitQi9EQuPLrWob2JvB0/w1iqrJ9hopupOyBXrOQ4QVPbys0PyPhBJ
 QS+aOnulExDCjAfY70mbC2Awbc8xovToxwnMX3tTnpC5Y382KZZSDGI
X-Developer-Key: i=hexin@hexin.host; a=ed25519;
 pk=XShmjlZrsbSLtSY1GT4Ptl+4KQ/QVjE9VGdvbN87rFk=
X-Endpoint-Received: by B4 Relay for hexin@hexin.host/20261130 with auth_id=1691
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The probe function spells out &client->dev in every dev_err() and devm_*
call.  Use the local pointer the mount matrix read already needs, which
also brings those lines well inside 80 columns.

Signed-off-by: He Xin <hexin@hexin.host>
---
 drivers/iio/accel/stk8ba50.c | 18 +++++++++---------
 1 file changed, 9 insertions(+), 9 deletions(-)

diff --git a/drivers/iio/accel/stk8ba50.c b/drivers/iio/accel/stk8ba50.c
index 69bbcc0478..0d817c760c 100644
--- a/drivers/iio/accel/stk8ba50.c
+++ b/drivers/iio/accel/stk8ba50.c
@@ -407,7 +407,7 @@ static int stk8ba50_probe(struct i2c_client *client)
 	struct iio_dev *indio_dev;
 	struct stk8ba50_data *data;
 
-	indio_dev = devm_iio_device_alloc(&client->dev, sizeof(*data));
+	indio_dev = devm_iio_device_alloc(dev, sizeof(*data));
 	if (!indio_dev)
 		return -ENOMEM;
 
@@ -433,7 +433,7 @@ static int stk8ba50_probe(struct i2c_client *client)
 	ret = i2c_smbus_write_byte_data(client,
 			STK8BA50_REG_SWRST, STK8BA50_RESET_CMD);
 	if (ret < 0) {
-		dev_err(&client->dev, "failed to reset sensor\n");
+		dev_err(dev, "failed to reset sensor\n");
 		goto err_power_off;
 	}
 
@@ -447,25 +447,25 @@ static int stk8ba50_probe(struct i2c_client *client)
 	ret = i2c_smbus_write_byte_data(client,
 			STK8BA50_REG_INTEN2, STK8BA50_DREADY_INT_MASK);
 	if (ret < 0) {
-		dev_err(&client->dev, "failed to set up interrupts\n");
+		dev_err(dev, "failed to set up interrupts\n");
 		goto err_power_off;
 	}
 	ret = i2c_smbus_write_byte_data(client,
 			STK8BA50_REG_INTMAP2, STK8BA50_DREADY_INT_MAP);
 	if (ret < 0) {
-		dev_err(&client->dev, "failed to set up interrupts\n");
+		dev_err(dev, "failed to set up interrupts\n");
 		goto err_power_off;
 	}
 
 	if (client->irq > 0) {
-		ret = devm_request_irq(&client->dev, client->irq,
+		ret = devm_request_irq(dev, client->irq,
 				       stk8ba50_data_rdy_trig_poll,
 				       IRQF_TRIGGER_RISING | IRQF_NO_THREAD,
 				       "stk8ba50_event", indio_dev);
 		if (ret)
 			goto err_power_off;
 
-		data->dready_trig = devm_iio_trigger_alloc(&client->dev,
+		data->dready_trig = devm_iio_trigger_alloc(dev,
 							   "%s-dev%d",
 							   indio_dev->name,
 							   iio_device_id(indio_dev));
@@ -478,7 +478,7 @@ static int stk8ba50_probe(struct i2c_client *client)
 		iio_trigger_set_drvdata(data->dready_trig, indio_dev);
 		ret = iio_trigger_register(data->dready_trig);
 		if (ret) {
-			dev_err(&client->dev, "iio trigger register failed\n");
+			dev_err(dev, "iio trigger register failed\n");
 			goto err_power_off;
 		}
 	}
@@ -488,13 +488,13 @@ static int stk8ba50_probe(struct i2c_client *client)
 					 stk8ba50_trigger_handler,
 					 &stk8ba50_buffer_setup_ops);
 	if (ret < 0) {
-		dev_err(&client->dev, "iio triggered buffer setup failed\n");
+		dev_err(dev, "iio triggered buffer setup failed\n");
 		goto err_trigger_unregister;
 	}
 
 	ret = iio_device_register(indio_dev);
 	if (ret < 0) {
-		dev_err(&client->dev, "device_register failed\n");
+		dev_err(dev, "device_register failed\n");
 		goto err_buffer_cleanup;
 	}
 

-- 
2.53.0

