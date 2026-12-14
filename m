From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Mon, 14 Dec 2026 14:44:08 +0800
Subject: [PATCH 8/8] iio: magnetometer: yamaha-yas530: handle unknown
 YAS530 versions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-iio-register-value-checks-v1-8-2b1df35ea10b@gmail.com>
References: <20261214-iio-register-value-checks-v1-0-2b1df35ea10b@gmail.com>
In-Reply-To: <20261214-iio-register-value-checks-v1-0-2b1df35ea10b@gmail.com>
To: Jonathan Cameron <jic23@kernel.org>
Cc: =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Denis Rastyogin <gerben@altlinux.org>, 
 Nishant Malpani <nish.malpani25@gmail.com>, 
 David Lechner <dlechner@baylibre.com>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Crt Mori <cmo@melexis.com>, Antoniu Miclaus <antoniu.miclaus@analog.com>, 
 Jagath Jog J <jagathjog1996@gmail.com>, Maoyi Xie <maoyixie.tju@gmail.com>, 
 Marcelo Schmitt <marcelo.schmitt@analog.com>, 
 Marek Vasut <marek.vasut@mailbox.org>, 
 Jean-Baptiste Maneyrol <jean-baptiste.maneyrol@tdk.com>, linux@analog.com, 
 linux-iio@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797230640; l=1540;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=F97j2M6bnKf5T8auP2LU1BBZkclY9pypndq1YOPINbw=;
 b=oXTwYhRuYG5wZ6rcp7aYN6PPqE0EWevvsdqjVvlYWclE/VXqb2YdGd4xx+OnwCPYAzwLje8sM
 LVx/7CWbElPD6kYG/ZsSD+M5Q8Z0mA53CXtApp4xh3zGf/yKuyD9LuB
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

yas530_get_calibration_data() takes the YAS530 version from two bits.
yas5xx_probe() prints version_names[version], and that array has two
entries. Version 2 or 3 reads past it into other fields of the chip
info. Version 2 prints a garbage name. On a 64-bit kernel, version 3
takes two integer fields as the string pointer.

The measurement code already uses the version B coefficient for any
version other than A. Warn about an unknown version and keep the
version B settings.

Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
Found with a CodeQL-based static analysis tool that we are developing.
Reproduced in a userspace harness under ASan and UBSan. Not tested on
hardware.

I used an LLM to help write the harness and this patch.
---
 drivers/iio/magnetometer/yamaha-yas530.c | 6 ++++++
 1 file changed, 6 insertions(+)

diff --git a/drivers/iio/magnetometer/yamaha-yas530.c b/drivers/iio/magnetometer/yamaha-yas530.c
index f9afe9a59464..a69504d9120d 100644
--- a/drivers/iio/magnetometer/yamaha-yas530.c
+++ b/drivers/iio/magnetometer/yamaha-yas530.c
@@ -838,6 +838,12 @@ static int yas530_get_calibration_data(struct yas5xx *yas5xx)
 
 	/* Extract version */
 	yas5xx->version = data[15] & GENMASK(1, 0);
+	if (yas5xx->version > YAS530_VERSION_B) {
+		dev_warn(yas5xx->dev,
+			 "unknown YAS530 version %u, using version B\n",
+			 yas5xx->version);
+		yas5xx->version = YAS530_VERSION_B;
+	}
 
 	/* Extract the calibration from the bitfield */
 	c->Cx = data[0] * 6 - 768;

-- 
2.34.1

