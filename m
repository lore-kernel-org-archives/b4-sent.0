From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Mon, 14 Dec 2026 14:44:04 +0800
Subject: [PATCH 4/8] iio: accel: adxl372: check the FIFO count in
 adxl372_trigger_handler()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-iio-register-value-checks-v1-4-2b1df35ea10b@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797230640; l=1451;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=LfOUT4NxEv3AZGQ/9rtKA/ETAAp0LTexro4FXf7V80U=;
 b=1UbEZgYQPsJXHvElB1kdpq1ZVX0fKjIZdgHx1e3UsO63gAmnIAL1vDRlH4/P0e2KR+CKSQ5N+
 6MFGifttcoLAP/RyIrEUOe481uOHhW5t2cjSkZbS01SWj5PBJbnm+iH
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

adxl372_trigger_handler() reads the 10-bit FIFO_ENTRIES count, subtracts
one sample set and reads the rest into fifo_buf, which holds 512
samples. A count that leaves more than 512 samples writes past the
buffer. A count below the set size wraps and does the same. The chip
reports at most 512 entries and sets FIFO_FULL only when the count
reaches the watermark, so this needs a chip or bus that returns a value
it should not.

Skip the FIFO read when the count is out of range.

Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
Found with a CodeQL-based static analysis tool that we are developing.
Reproduced in a userspace harness under ASan and UBSan. Not tested on
hardware.

I used an LLM to help write the harness and this patch.
---
 drivers/iio/accel/adxl372.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/iio/accel/adxl372.c b/drivers/iio/accel/adxl372.c
index a880ff4bfce1..7ec9bc6b249a 100644
--- a/drivers/iio/accel/adxl372.c
+++ b/drivers/iio/accel/adxl372.c
@@ -713,6 +713,10 @@ static irqreturn_t adxl372_trigger_handler(int irq, void  *p)
 
 	if (st->fifo_mode != ADXL372_FIFO_BYPASSED &&
 	    ADXL372_STATUS_1_FIFO_FULL(status1)) {
+		if (fifo_entries < st->fifo_set_size ||
+		    fifo_entries > ADXL372_FIFO_SIZE)
+			goto err;
+
 		/*
 		 * When reading data from multiple axes from the FIFO,
 		 * to ensure that data is not overwritten and stored out

-- 
2.34.1

