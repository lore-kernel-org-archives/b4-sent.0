From: Weidong Wang <weidongw@illinois.edu>
Date: Mon, 07 Dec 2026 15:15:49 -0600
Subject: [PATCH v2 1/2] iio: pressure: hp206c: Drop the unofficial ACPI ID
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-kbug-l2432-v2-1-bc28f39879f9@illinois.edu>
References: <20261207-kbug-l2432-v2-0-bc28f39879f9@illinois.edu>
In-Reply-To: <20261207-kbug-l2432-v2-0-bc28f39879f9@illinois.edu>
To: Jonathan Cameron <jic23@kernel.org>
Cc: David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Joshua Crofts <crofts@kernel.org>, 
 Leonard Crestez <cdleonard@gmail.com>, linux-iio@vger.kernel.org, 
 Andy Shevchenko <andriy.shevchenko@intel.com>, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796678148; l=1331;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=bjAGgHX2MS7bFfn9uzxP5Qm82taoH00HXtIcXz7l/PI=;
 b=DOnag/UsYV+sEyd+bYJT9sPG5rthbqgAu3Y8WC4C463f7jEBVZFli3dsbfzFvaqUFCCNyo0Yq
 IkYtgnPDKBDBtGe8cb1y41+nnr4ngvwiwtZDhJjbaim8khCu+hIE3hG
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver matches the ACPI ID HOP206C, added together with the driver.
"HOP" is not a registered ACPI or PNP vendor ID, and no device with this
ID is known.

Binding through it would also oops: probe takes the IIO device name
from the I2C id table entry, and an ACPI-enumerated client matches no
entry, so i2c_client_get_device_id() returns NULL.

Drop the ACPI ID. The device can still be instantiated by its I2C name.

Found by a static analysis tool.

Suggested-by: Andy Shevchenko <andriy.shevchenko@intel.com>
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
 drivers/iio/pressure/hp206c.c | 7 -------
 1 file changed, 7 deletions(-)

diff --git a/drivers/iio/pressure/hp206c.c b/drivers/iio/pressure/hp206c.c
index 29797dd9af85..e8e4ccaef859 100644
--- a/drivers/iio/pressure/hp206c.c
+++ b/drivers/iio/pressure/hp206c.c
@@ -399,18 +399,11 @@ static const struct i2c_device_id hp206c_id[] = {
 };
 MODULE_DEVICE_TABLE(i2c, hp206c_id);
 
-static const struct acpi_device_id hp206c_acpi_match[] = {
-	{ .id = "HOP206C" },
-	{ }
-};
-MODULE_DEVICE_TABLE(acpi, hp206c_acpi_match);
-
 static struct i2c_driver hp206c_driver = {
 	.probe = hp206c_probe,
 	.id_table = hp206c_id,
 	.driver = {
 		.name = "hp206c",
-		.acpi_match_table = hp206c_acpi_match,
 	},
 };
 

-- 
2.54.0

