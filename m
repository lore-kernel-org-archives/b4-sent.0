From: Ram Jhydell Balala <rjbalala.thefrontier@gmail.com>
Date: Sat, 26 Dec 2026 15:21:22 +0800
Subject: [PATCH] staging: iio: frequency: ad9834: remove unnecessary else
 after return
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-my-iio-work-v1-1-cbf7efbe0d56@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MQQqDMBAF0KsMf+1AM7WKuYq4kDi2Q9FIAmqR3
 L3gO8C7kDWZZni6kHS3bHGFJ1cRwmdc38o2wRPkIY0TaXj5sVnkI6YvP7Vuu5e4LoQJFWFLOtt
 5b/1Qyh9EGURrXQAAAA==
X-Change-ID: 20261226-my-iio-work-3e4795219ccd
To: =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Michael Hennerich <Michael.Hennerich@analog.com>, 
 Jonathan Cameron <jic23@kernel.org>, David Lechner <dlechner@baylibre.com>, 
 Andy Shevchenko <andy@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux@analog.com, linux-iio@vger.kernel.org, 
 linux-staging@lists.linux.dev, 
 Ram Jhydell Balala <rjbalala.thefrontier@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798269686; l=1504;
 i=rjbalala.thefrontier@gmail.com; s=20261226; h=from:subject:message-id;
 bh=e+TRtOS/trxvwyLqTenOMyoIyaGtJejDmdd5IfcmzAo=;
 b=0LCUaIBHCCVTZdr01JiXnztyiGq5PoJK+uRkhtBosanwBN3Snq/eNV4aDd2YUSfM8jhzuK6mv
 SNjg9XoF3rYDBLYKKds8wX6VtHoi5omKKrTbvJ6PQolFJze7yhvCZNH
X-Developer-Key: i=rjbalala.thefrontier@gmail.com; a=ed25519;
 pk=s3HXxlLBzG3qmaiRTitDiqOwxXR3yGnMA9nGlBePHxY=
X-Endpoint-Received: by B4 Relay for rjbalala.thefrontier@gmail.com/20261226 with auth_id=1996
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Remove a redundant else branch after returning -EINVAL when
configuring the triangle wave mode, and unify the common AD9834_MODE
bit assignment. This fixes a checkpatch.pl warning and simplifies
control flow without changing any behavior.

Signed-off-by: Ram Jhydell Balala <rjbalala.thefrontier@gmail.com>
---
 drivers/staging/iio/frequency/ad9834.c | 10 ++++------
 1 file changed, 4 insertions(+), 6 deletions(-)

diff --git a/drivers/staging/iio/frequency/ad9834.c b/drivers/staging/iio/frequency/ad9834.c
index 9cb1fcbcb1ba..b681c0884523 100644
--- a/drivers/staging/iio/frequency/ad9834.c
+++ b/drivers/staging/iio/frequency/ad9834.c
@@ -259,14 +259,12 @@ static ssize_t ad9834_store_wavetype(struct device *dev,
 			if (is_ad9833_7)
 				st->control &= ~AD9834_OPBITEN;
 		} else if (sysfs_streq(buf, "triangle")) {
-			if (is_ad9833_7) {
+			if (is_ad9833_7)
 				st->control &= ~AD9834_OPBITEN;
-				st->control |= AD9834_MODE;
-			} else if (st->control & AD9834_OPBITEN) {
+			else if (st->control & AD9834_OPBITEN)
 				return -EINVAL;	/* AD9834 reserved mode */
-			} else {
-				st->control |= AD9834_MODE;
-			}
+
+			st->control |= AD9834_MODE;
 		} else if (is_ad9833_7 && sysfs_streq(buf, "square")) {
 			st->control &= ~AD9834_MODE;
 			st->control |= AD9834_OPBITEN;

---
base-commit: 0531f18b3cf9074eba0455214951a50fda55ea2a
change-id: 20261226-my-iio-work-3e4795219ccd

Best regards,
-- 
Ram Jhydell Balala <rjbalala.thefrontier@gmail.com>

