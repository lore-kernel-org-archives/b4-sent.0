From: Bruce Tsao <bruce.tsao@analog.com>
Date: Thu, 31 Dec 2026 22:45:44 +0800
Subject: [PATCH v3 8/9] iio: dac: ad5758: use MICRO for the full scale
 constant
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ad5413-upstream-v3-8-cdb880ce3280@analog.com>
References: <20261231-ad5413-upstream-v3-0-cdb880ce3280@analog.com>
In-Reply-To: <20261231-ad5413-upstream-v3-0-cdb880ce3280@analog.com>
To: =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 Andy Shevchenko <andy@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Philipp Zabel <p.zabel@pengutronix.de>
Cc: linux@analog.com, linux-iio@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Bruce Tsao <bruce.tsao@analog.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798728353; l=1015;
 i=bruce.tsao@analog.com; s=20261017; h=from:subject:message-id;
 bh=rY4D57rmZ+mFvbj6SXoBeax0n0gBU1qKHgznoUAbsns=;
 b=TGVd1tJNP2KiVVABcFOP5nQrjdHsIPyZEhUVbKVb/FK6yzOOI6m2iF5dRNr7dkhqLuUOA4A/2
 p779E6o0Ur8DQK0Jm/ctjFzqJQrNpNN2cHpg4vf2J86kxrnBWPnRahA
X-Developer-Key: i=bruce.tsao@analog.com; a=ed25519;
 pk=dT7qI1i91oYvnYmY2ljmdZ0ZQoCZIzrQ8hnsyjuBedg=
X-Endpoint-Received: by B4 Relay for bruce.tsao@analog.com/20261017 with auth_id=1215
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Write the full scale constant as 65535ULL * MICRO instead of a literal
with six trailing zeros, so that the scaling by one million is visible
at a glance.

No functional change intended: the value is still 65535000000.

Signed-off-by: Bruce Tsao <bruce.tsao@analog.com>
---
 drivers/iio/dac/ad5758.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/iio/dac/ad5758.c b/drivers/iio/dac/ad5758.c
index de74335e6b29..7fb416f2875e 100644
--- a/drivers/iio/dac/ad5758.c
+++ b/drivers/iio/dac/ad5758.c
@@ -17,6 +17,7 @@
 #include <linux/regulator/consumer.h>
 #include <linux/spi/spi.h>
 #include <linux/unaligned.h>
+#include <linux/units.h>
 #include <linux/gpio/consumer.h>
 
 #include <linux/iio/iio.h>
@@ -93,7 +94,7 @@
 
 #define AD5758_WR_FLAG_MSK(x)		(0x80 | ((x) & 0x1F))
 
-#define AD5758_FULL_SCALE_MICRO	65535000000ULL
+#define AD5758_FULL_SCALE_MICRO	(65535ULL * MICRO)
 
 /**
  * struct ad5758_chip_info - chip specific information

-- 
2.53.0

