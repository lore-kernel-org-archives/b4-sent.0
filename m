From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Mon, 14 Dec 2026 14:44:05 +0800
Subject: [PATCH 5/8] iio: imu: inv_icm42600: clamp the FIFO count to the
 buffer size
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-iio-register-value-checks-v1-5-2b1df35ea10b@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797230640; l=1621;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=OKMhg2vlOmDV80UlMtYcRXjvoj0elA8BJYGypTSfG2g=;
 b=mPDln43YOnYnHF/I+in25VzkaGI9QyjOGMecISemcTJVEkIsAhxQVSUBtZwyPCQJMViCJlmJl
 UqjU9jv5htOBIx3L4uaqlKzKZ1LOKXI9uT8dSq65dyvzn1jxjfPBhpj
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the hwfifo flush path, inv_icm42600_buffer_fifo_read() limits the
FIFO_COUNT read from the chip only to max * 16 bytes. max follows the
size of a read() on the buffer. With max above 130, a count above the
2080 bytes of st->fifo.data makes regmap_noinc_read() write past it.
This needs a chip or bus that returns a count it should not.

Clamp max_count to the size of st->fifo.data, as was done for
inv_icm45600 in commit 97e20f3d8630 ("iio: imu: inv_icm45600: clamp the
device-reported FIFO sample count").

Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
Found with a CodeQL-based static analysis tool that we are developing.
Reproduced in a userspace harness under ASan. Not tested on hardware.

I used an LLM to help write the harness and this patch.
---
 drivers/iio/imu/inv_icm42600/inv_icm42600_buffer.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/iio/imu/inv_icm42600/inv_icm42600_buffer.c b/drivers/iio/imu/inv_icm42600/inv_icm42600_buffer.c
index 2f72e11a6e31..34ea5c641fea 100644
--- a/drivers/iio/imu/inv_icm42600/inv_icm42600_buffer.c
+++ b/drivers/iio/imu/inv_icm42600/inv_icm42600_buffer.c
@@ -481,7 +481,8 @@ int inv_icm42600_buffer_fifo_read(struct inv_icm42600_state *st,
 					raw_fifo_count, sizeof(*raw_fifo_count));
 		if (ret)
 			return ret;
-		max_count = max * INV_ICM42600_FIFO_2SENSORS_PACKET_SIZE;
+		max_count = min(max * INV_ICM42600_FIFO_2SENSORS_PACKET_SIZE,
+				sizeof(st->fifo.data));
 		st->fifo.count = min(be16_to_cpup(raw_fifo_count), max_count);
 		if (st->fifo.count == 0)
 			return 0;

-- 
2.34.1

